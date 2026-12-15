import 'dart:async';

import 'package:devmate/features/chat_history/domain/entities/chat_summary.dart';
import 'package:devmate/features/chat_history/domain/repositories/chat_history_access.dart';
import 'package:devmate/features/chat_history/presentation/cubit/chat_history_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _History implements ChatHistoryAccess {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  final pending = <Completer<List<ChatSummary>>>[];
  bool messages = false;
  bool deleted = false;
  bool failCreate = false;

  @override
  Future<List<ChatSummary>> list() {
    final completer = Completer<List<ChatSummary>>();
    pending.add(completer);
    return completer.future;
  }

  @override
  Future<ChatSummary> create() async {
    if (failCreate) throw StateError('failed');
    return ChatSummary(id: '1', title: '', updatedAt: DateTime.utc(2025));
  }

  @override
  Future<void> delete(String id) async => deleted = true;

  @override
  Future<bool> hasMessages(String id) async => messages;
}

void main() {
  test('latest load wins even if an earlier read finishes later', () async {
    final repo = _History();
    final cubit = ChatHistoryCubit(repo);
    final first = cubit.load();
    final second = cubit.load();
    final newest = ChatSummary(
      id: 'new',
      title: 'New',
      updatedAt: DateTime.utc(2025),
    );
    repo.pending[1].complete([newest]);
    await second;
    repo.pending[0].complete([]);
    await first;
    expect(cubit.state.chats.single.id, 'new');
    await cubit.close();
  });

  test('loaded chat summaries are copied into an immutable snapshot', () async {
    final repo = _History();
    final cubit = ChatHistoryCubit(repo);
    final loading = cubit.load();
    final chats = [
      ChatSummary(id: 'chat', title: 'Saved', updatedAt: DateTime.utc(2025)),
    ];
    repo.pending.single.complete(chats);
    await loading;

    chats.clear();
    expect(cubit.state.chats, hasLength(1));
    expect(cubit.state.chats.clear, throwsUnsupportedError);
    await cubit.close();
  });

  test('only deletes a newly created conversation when it is empty', () async {
    final repo = _History();
    final cubit = ChatHistoryCubit(repo);
    final chat = await cubit.create();
    expect(chat?.id, '1');
    expect(cubit.state.busy, isTrue);
    repo.messages = true;
    expect(await cubit.removeIfEmpty('1'), isFalse);
    expect(repo.deleted, isFalse);
    repo.messages = false;
    expect(await cubit.removeIfEmpty('1'), isTrue);
    expect(repo.deleted, isTrue);
    cubit.finishCreation();
    expect(cubit.state.busy, isFalse);
    await cubit.close();
  });

  test('delete reloads history and reports a read failure', () async {
    final repo = _History();
    final cubit = ChatHistoryCubit(repo);
    final deletion = cubit.delete('1');
    await Future<void>.delayed(Duration.zero);
    expect(repo.deleted, isTrue);
    repo.pending.single.completeError(StateError('read failed'));
    await deletion;
    expect(cubit.state.loading, isFalse);
    expect(cubit.state.readError, isTrue);
    await cubit.close();
  });

  test('create failure resets busy state', () async {
    final repo = _History()..failCreate = true;
    final cubit = ChatHistoryCubit(repo);
    await expectLater(cubit.create(), throwsStateError);
    expect(cubit.state.busy, isFalse);
    await cubit.close();
  });
}
