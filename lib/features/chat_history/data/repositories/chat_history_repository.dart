import 'dart:convert';

import 'package:injectable/injectable.dart';
import 'package:sembast/sembast.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../ai_settings/domain/entities/llm_error_kind.dart';
import '../../domain/entities/chat_archive.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_summary.dart';
import '../../domain/repositories/chat_history_access.dart';
import '../datasources/chat_history_factory_io.dart'
    if (dart.library.js_interop) '../datasources/chat_history_factory_web.dart'
    as platform;

class _MissingConversationException implements Exception {}

class _SavedChat {
  const _SavedChat({
    required this.id,
    required this.title,
    required this.updatedAt,
  });
  final String id;
  final String title;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  static _SavedChat parse(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid chat');
    final id = raw['id'];
    final title = raw['title'];
    final date = raw['updatedAt'];
    if (id is! String ||
        id.isEmpty ||
        title is! String ||
        date is! String ||
        DateTime.tryParse(date) == null) {
      throw const FormatException('Invalid chat metadata');
    }
    return _SavedChat(id: id, title: title, updatedAt: DateTime.parse(date));
  }
}

typedef OpenChatHistoryDatabase = Future<Database> Function();

Map<String, Object?> _backupMessage(ChatMessage message) =>
    {...messageToJson(message)}..remove('errorDetail');

Map<String, Object?> messageToJson(ChatMessage message) => {
  'role': message.role.name,
  'text': message.text,
  if (message.failed) 'failed': true,
  if (message.errorKind != null) 'errorKind': message.errorKind!.name,
  if (message.errorDetail != null) 'errorDetail': message.errorDetail,
};

ChatMessage messageFromJson(Object? raw) {
  if (raw is! Map ||
      raw['text'] is! String ||
      (raw['role'] != 'user' && raw['role'] != 'assistant') ||
      (raw['failed'] != null && raw['failed'] is! bool) ||
      (raw['errorKind'] != null && raw['errorKind'] is! String) ||
      (raw['errorDetail'] != null && raw['errorDetail'] is! String)) {
    throw const FormatException('Invalid chat message');
  }
  final kind = raw['errorKind'];
  return ChatMessage(
    role: raw['role'] == 'user'
        ? ChatMessageRole.user
        : ChatMessageRole.assistant,
    text: raw['text'] as String,
    failed: raw['failed'] == true,
    errorKind: kind == null
        ? null
        : LlmErrorKind.values.where((value) => value.name == kind).firstOrNull,
    errorDetail: raw['errorDetail'] as String?,
  );
}

/// Sembast adapter for the Chat History Domain contract. Database names, stores,
/// record keys, and payload fields intentionally retain their v1 schema.
class ChatHistoryRepository implements ChatHistoryAccess {
  ChatHistoryRepository({OpenChatHistoryDatabase? openDatabase})
    : _open = openDatabase ?? platform.openChatHistoryDatabase;

  final Future<Database> Function() _open;
  Future<Database>? _database;
  final _chats = stringMapStoreFactory.store('chats');
  final _messages = stringMapStoreFactory.store('messages');
  int _nextId = 0;

  Future<Database> get database => _database ??= _open();
  ChatSummary _summary(_SavedChat chat) =>
      ChatSummary(id: chat.id, title: chat.title, updatedAt: chat.updatedAt);

  Future<Result<T>> _capture<T>(
    Future<T> Function() action, {
    required bool writing,
  }) async {
    try {
      return Result.success(await action());
    } on _MissingConversationException {
      return const Result.failure(StorageFailure.write());
    } on Exception {
      return Result.failure(
        writing ? const StorageFailure.write() : const StorageFailure.read(),
      );
    }
  }

  @override
  Future<Result<List<ChatSummary>>> list() => _capture(_list, writing: false);
  @override
  Future<Result<ChatSummary>> create() => _capture(_create, writing: true);
  @override
  Future<Result<ChatSummary?>> get(String id) =>
      _capture(() => _get(id), writing: false);
  @override
  Future<Result<List<ChatMessage>>> loadMessages(String id) =>
      _capture(() => _loadMessages(id), writing: false);
  @override
  Future<Result<void>> saveMessages(String id, List<ChatMessage> messages) =>
      _capture(() => _saveMessages(id, messages), writing: true);
  @override
  Future<Result<bool>> saveInterruptedIfPending(
    String id,
    List<ChatMessage> messages,
  ) => _capture(() => _saveInterruptedIfPending(id, messages), writing: true);
  @override
  Future<Result<List<ChatArchiveSnapshot>>> export() =>
      _capture(_export, writing: false);
  @override
  Future<Result<void>> import(
    List<ChatArchiveSnapshot> chats, {
    required bool merge,
  }) => _capture(() => _import(chats, merge: merge), writing: true);
  @override
  Future<Result<void>> delete(String id) =>
      _capture(() => _delete(id), writing: true);
  @override
  Future<Result<bool>> hasMessages(String id) =>
      _capture(() => _hasMessages(id), writing: false);

  Future<List<ChatSummary>> _list() async {
    final records = await _chats.find(await database);
    final chats = <_SavedChat>[];
    for (final record in records) {
      try {
        final chat = _SavedChat.parse(record.value);
        if (chat.title.isNotEmpty) chats.add(chat);
      } on FormatException {
        // A corrupt record must not hide the other conversations.
      }
    }
    chats.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return chats.map(_summary).toList(growable: false);
  }

  Future<ChatSummary?> _get(String id) async {
    final value = await _chats.record(id).get(await database);
    return value == null ? null : _summary(_SavedChat.parse(value));
  }

  Future<ChatSummary> _create() async {
    final db = await database;
    late _SavedChat chat;
    await db.transaction((transaction) async {
      do {
        final id = '${DateTime.now().microsecondsSinceEpoch}-${_nextId++}';
        chat = _SavedChat(id: id, title: '', updatedAt: DateTime.now());
      } while (await _chats.record(chat.id).exists(transaction));
      await _chats.record(chat.id).put(transaction, chat.toJson());
    });
    return _summary(chat);
  }

  Future<List<ChatMessage>> _loadMessages(String id) async {
    final records = await _messages.find(
      await database,
      finder: Finder(
        filter: Filter.equals('chatId', id),
        sortOrders: [SortOrder('index')],
      ),
    );
    return List.unmodifiable([
      for (final record in records) messageFromJson(record.value),
    ]);
  }

  Future<void> _saveMessages(String id, List<ChatMessage> messages) async {
    final db = await database;
    await db.transaction(
      (transaction) => _writeMessages(transaction, id, messages),
    );
  }

  Future<bool> _saveInterruptedIfPending(
    String id,
    List<ChatMessage> messages,
  ) async {
    if (messages.isEmpty) return false;
    final db = await database;
    return db.transaction((transaction) async {
      final previous = await _messages.find(
        transaction,
        finder: Finder(filter: Filter.equals('chatId', id)),
      );
      if (previous.length != messages.length) return false;
      final last = previous
          .where((record) => record.key == '$id:${messages.length - 1}')
          .firstOrNull;
      if (last == null ||
          last.value['role'] != 'assistant' ||
          last.value['failed'] != true ||
          last.value['errorKind'] != LlmErrorKind.interrupted.name ||
          last.value['text'] != '') {
        return false;
      }
      await _writeMessages(transaction, id, messages);
      return true;
    });
  }

  Future<void> _writeMessages(
    Transaction transaction,
    String id,
    List<ChatMessage> messages,
  ) async {
    final existing = await _chats.record(id).get(transaction);
    if (existing == null) {
      throw _MissingConversationException();
    }
    final previous = await _messages.find(
      transaction,
      finder: Finder(filter: Filter.equals('chatId', id)),
    );
    for (final record in previous) {
      final index = record.value['index'];
      if (index is! int || index >= messages.length) {
        await _messages.record(record.key).delete(transaction);
      }
    }
    for (var index = 0; index < messages.length; index++) {
      await _messages.record('$id:$index').put(transaction, {
        'chatId': id,
        'index': index,
        ...messageToJson(messages[index]),
      });
    }
    final original = _SavedChat.parse(existing);
    final first = messages
        .where((message) => message.role == ChatMessageRole.user)
        .firstOrNull;
    final title = first == null
        ? original.title
        : first.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    await _chats
        .record(id)
        .put(
          transaction,
          _SavedChat(
            id: id,
            title: title.runes.length > 60
                ? '${String.fromCharCodes(title.runes.take(60))}…'
                : title,
            updatedAt: DateTime.now(),
          ).toJson(),
        );
  }

  Future<void> _delete(String id) async {
    final db = await database;
    await db.transaction((transaction) async {
      await _messages.delete(
        transaction,
        finder: Finder(filter: Filter.equals('chatId', id)),
      );
      await _chats.record(id).delete(transaction);
    });
  }

  Future<bool> _hasMessages(String id) async =>
      (await _loadMessages(id)).isNotEmpty;

  Future<List<ChatArchiveSnapshot>> _export() async {
    final db = await database;
    return db.transaction((transaction) async {
      final result = <ChatArchiveSnapshot>[];
      for (final record in await _chats.find(transaction)) {
        final chat = _SavedChat.parse(record.value);
        if (chat.title.isEmpty) continue;
        final messages = await _messages.find(
          transaction,
          finder: Finder(
            filter: Filter.equals('chatId', chat.id),
            sortOrders: [SortOrder('index')],
          ),
        );
        result.add(
          ChatArchiveSnapshot(
            chat: _summary(chat),
            messages: [
              for (final message in messages) messageFromJson(message.value),
            ],
          ),
        );
      }
      return result;
    });
  }

  bool _sameArchive(
    _SavedChat candidate,
    List<RecordSnapshot<String, Map<String, Object?>>> records,
    ChatArchiveSnapshot archive,
  ) =>
      candidate.title == archive.chat.title &&
      candidate.updatedAt.isAtSameMomentAs(archive.chat.updatedAt) &&
      records.length == archive.messages.length &&
      List.generate(
        records.length,
        (index) =>
            jsonEncode(_backupMessage(messageFromJson(records[index].value))) ==
            jsonEncode(_backupMessage(archive.messages[index])),
      ).every((same) => same);

  Future<void> _import(
    List<ChatArchiveSnapshot> incoming, {
    required bool merge,
  }) async {
    final db = await database;
    await db.transaction((transaction) async {
      if (!merge) {
        await _messages.delete(transaction);
        await _chats.delete(transaction);
      }
      for (final archive in incoming) {
        var chat = _SavedChat(
          id: archive.chat.id,
          title: archive.chat.title,
          updatedAt: archive.chat.updatedAt,
        );
        final existing = await _chats.record(chat.id).get(transaction);
        if (existing != null) {
          final existingMessages = await _messages.find(
            transaction,
            finder: Finder(
              filter: Filter.equals('chatId', chat.id),
              sortOrders: [SortOrder('index')],
            ),
          );
          if (_sameArchive(
            _SavedChat.parse(existing),
            existingMessages,
            archive,
          )) {
            continue;
          }
          var alreadyImported = false;
          for (final record in await _chats.find(transaction)) {
            final candidate = _SavedChat.parse(record.value);
            if (candidate.id == chat.id || candidate.title != chat.title) {
              continue;
            }
            final candidateMessages = await _messages.find(
              transaction,
              finder: Finder(
                filter: Filter.equals('chatId', candidate.id),
                sortOrders: [SortOrder('index')],
              ),
            );
            if (_sameArchive(candidate, candidateMessages, archive)) {
              alreadyImported = true;
              break;
            }
          }
          if (alreadyImported) continue;
          String newId;
          do {
            newId = '${DateTime.now().microsecondsSinceEpoch}-${_nextId++}';
          } while (await _chats.record(newId).exists(transaction));
          chat = _SavedChat(
            id: newId,
            title: chat.title,
            updatedAt: chat.updatedAt,
          );
        }
        await _chats.record(chat.id).put(transaction, chat.toJson());
        for (var index = 0; index < archive.messages.length; index++) {
          await _messages.record('${chat.id}:$index').put(transaction, {
            'chatId': chat.id,
            'index': index,
            ...messageToJson(archive.messages[index]),
          });
        }
      }
    });
  }

  @disposeMethod
  Future<void> close() async {
    final opened = _database;
    if (opened == null) return;
    await (await opened).close();
    _database = null;
  }
}
