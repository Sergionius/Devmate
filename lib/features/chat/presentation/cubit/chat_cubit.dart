import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:flutter/services.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../ai_settings/domain/entities/llm_error_kind.dart';
import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../ai_settings/domain/entities/search_configuration.dart';
import '../../../ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../../catalog/domain/repositories/catalog_editor.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../../chat_history/domain/entities/chat_message.dart';
import '../../../chat_history/domain/repositories/chat_history_access.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import '../../domain/entities/topic_draft.dart';
import '../../domain/repositories/chat_reply_parser.dart';
import '../../domain/repositories/chat_session.dart';
import '../../domain/repositories/chat_session_factory.dart';
import 'chat_state.dart';

class ChatCubit extends Cubit<ChatState> {
  ChatCubit({
    required this.settingsRepository,
    required this.sessionFactory,
    required this.replyParser,
    this.systemPrompt = '',
    this.catalog,
    this.catalogEditor,
    this.appendToTopic,
    this.editQuestionId,
    this.completeQuestionId,
    this.answerRecorder,
    this.progress,
    this.historyRepository,
    this.chatId,
  }) : super(const ChatState());

  final AiSettingsRepository settingsRepository;
  final ChatSessionFactory sessionFactory;
  final ChatReplyParser replyParser;
  final String systemPrompt;
  final CatalogReader? catalog;
  final CatalogEditor? catalogEditor;
  final String? appendToTopic;
  final String? editQuestionId;
  final String? completeQuestionId;
  final QuestionAnswerRecorder? answerRecorder;
  final ProgressReader? progress;
  final ChatHistoryAccess? historyRepository;
  final String? chatId;

  SearchConfiguration _searchConfiguration = const SearchConfiguration();
  List<ChatMessage> _savedMessages = const [];
  ChatSessionPort? _session;
  StreamSubscription<ChatSessionEvent>? _sessionEvents;
  bool _replyInFlight = false;
  bool _streamInterrupted = false;
  bool _reloadPending = false;
  bool _disposed = false;

  ChatPhase get settingsPhase => state.phase;
  bool get configured => state.configured;
  bool get sessionReady => _session != null;
  bool get historyLoadFailed => state.historyLoadFailed;
  bool get persistenceError => state.persistenceError;
  bool get streaming => state.streaming;
  bool get draftSaving => state.draftSaving;
  TopicDraft? get draft => state.draft;
  AnswerUpdate? get answerUpdate => state.answerUpdate;
  List<ChatMessage> get messages => state.messages;

  String? get appendTopicTitle => appendToTopic == null
      ? null
      : catalog?.topicById(appendToTopic!)?.title ?? appendToTopic;

  String? get retryPrompt {
    final history = state.messages;
    if (state.streaming ||
        history.length < 2 ||
        history.last.role != ChatMessageRole.assistant ||
        !history.last.failed ||
        history[history.length - 2].role != ChatMessageRole.user) {
      return null;
    }
    return history[history.length - 2].text;
  }

  void _emit(ChatState next) {
    if (!_disposed && !isClosed) emit(next);
  }

  Future<void> loadSettings() async {
    _emit(state.copyWith(phase: ChatPhase.loading));
    var historyFailed = false;
    try {
      final settingsResult = await settingsRepository.load();
      if (settingsResult case Failure<LlmSettings>(:final failure)) {
        _emit(state.copyWith(phase: ChatPhase.error, failure: failure));
        return;
      }
      final settings = (settingsResult as Success<LlmSettings>).value;
      final searchResult = await settingsRepository.loadSearchConfiguration();
      if (searchResult case Failure<SearchConfiguration>(:final failure)) {
        _emit(state.copyWith(phase: ChatPhase.error, failure: failure));
        return;
      }
      final search = (searchResult as Success<SearchConfiguration>).value;
      if (historyRepository != null && chatId != null) {
        historyFailed = true;
        final conversation = await historyRepository!.get(chatId!);
        if (conversation.isFailure || conversation.valueOrNull == null) {
          _emit(
            state.copyWith(phase: ChatPhase.error, historyLoadFailed: true),
          );
          return;
        }
        final messages = await historyRepository!.loadMessages(chatId!);
        if (messages.isFailure) {
          _emit(
            state.copyWith(phase: ChatPhase.error, historyLoadFailed: true),
          );
          return;
        }
        _savedMessages = messages.valueOrNull!;
        historyFailed = false;
      }
      if (_disposed) return;
      _searchConfiguration = search;
      if (settings.isConfigured) _attachSession(settings);
      _emit(
        state.copyWith(
          phase: ChatPhase.ready,
          configured: settings.isConfigured,
          historyLoadFailed: false,
          failure: null,
          messages: _session?.messages ?? const [],
        ),
      );
    } catch (error, stackTrace) {
      if (historyFailed) {
        _emit(state.copyWith(phase: ChatPhase.error, historyLoadFailed: true));
        return;
      }
      if (error is PlatformException || error is MissingPluginException) {
        _emit(
          state.copyWith(
            phase: ChatPhase.error,
            historyLoadFailed: false,
            failure: const StorageFailure.read(),
          ),
        );
        return;
      }
      _emit(
        state.copyWith(
          phase: ChatPhase.error,
          historyLoadFailed: false,
          failure: null,
        ),
      );
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  void _attachSession(LlmSettings settings) {
    if (_session != null) return;
    final session = sessionFactory.create(
      ChatSessionRequest(
        settings: settings,
        systemPrompt: systemPrompt,
        initialMessages: _savedMessages,
        catalog: catalog,
        progress: progress,
        searchConfiguration: _searchConfiguration,
        editQuestionId: editQuestionId,
        completeQuestionId: completeQuestionId,
        answerRecorder: answerRecorder,
      ),
    );
    _session = session;
    _sessionEvents = session.events.listen((event) {
      if (event is ChatSessionUpdated) {
        _emit(state.copyWith(messages: event.messages));
      }
    });
  }

  void _detachSession() {
    unawaited(_sessionEvents?.cancel());
    _sessionEvents = null;
    _session?.dispose();
    _session = null;
  }

  Future<void> reloadSettings() async {
    if (state.streaming) {
      _reloadPending = true;
      return;
    }
    _detachSession();
    _emit(state.copyWith(draft: null, answerUpdate: null));
    await loadSettings();
  }

  Future<void> retry() async {
    final prompt = retryPrompt;
    if (prompt != null) await send(prompt, retry: true);
  }

  Future<void> send(
    String text, {
    bool retry = false,
    void Function()? onAccepted,
  }) async {
    text = text.trim();
    final session = _session;
    if (text.isEmpty || state.streaming || session == null || _disposed) return;
    _emit(state.copyWith(streaming: true, persistenceError: false));
    if (!retry && historyRepository != null && chatId != null) {
      final pending = <ChatMessage>[
        ...session.messages,
        ChatMessage(role: ChatMessageRole.user, text: text),
        const ChatMessage(
          role: ChatMessageRole.assistant,
          text: '',
          failed: true,
          errorKind: LlmErrorKind.interrupted,
        ),
      ];
      try {
        final result = await historyRepository!.saveMessages(chatId!, pending);
        if (result.isFailure) {
          _emit(state.copyWith(streaming: false, persistenceError: true));
          return;
        }
        _savedMessages = pending;
      } catch (_) {
        _emit(state.copyWith(streaming: false, persistenceError: true));
        return;
      }
    }
    if (_disposed) return;
    onAccepted?.call();
    _replyInFlight = true;
    try {
      await for (final _ in session.send(text, retry: retry)) {}
    } catch (_) {
      // The session reports its own failure state through its message snapshot.
    } finally {
      _replyInFlight = false;
      if (!_disposed) _parseReplyActions(session);
    }

    if (historyRepository != null && chatId != null) {
      var messages = session.messages;
      if (_streamInterrupted &&
          messages.isNotEmpty &&
          messages.last.role == ChatMessageRole.assistant &&
          !messages.last.failed) {
        final last = messages.last;
        messages = [
          ...messages.take(messages.length - 1),
          ChatMessage(
            role: last.role,
            text: last.text,
            failed: true,
            errorKind: LlmErrorKind.interrupted,
            errorDetail: last.errorDetail,
          ),
        ];
      }
      try {
        var saved = true;
        if (_streamInterrupted) {
          final result = await historyRepository!.saveInterruptedIfPending(
            chatId!,
            messages,
          );
          saved = result.valueOrNull ?? false;
          if (result.isFailure) {
            _emit(state.copyWith(persistenceError: true));
          }
        } else {
          final result = await historyRepository!.saveMessages(
            chatId!,
            messages,
          );
          saved = result.isSuccess;
          if (result.isFailure) {
            _emit(state.copyWith(persistenceError: true));
          }
        }
        if (saved) {
          _savedMessages = messages;
          _emit(state.copyWith(persistenceError: false));
        }
      } catch (_) {
        _emit(state.copyWith(persistenceError: true));
      }
    }
    _emit(state.copyWith(streaming: false));
    if (_reloadPending && !_disposed) {
      _reloadPending = false;
      await reloadSettings();
    }
  }

  void _parseReplyActions(ChatSessionPort session) {
    if (catalog == null ||
        session.messages.isEmpty ||
        session.messages.last.failed) {
      return;
    }
    final reply = session.messages.last.text;
    if (editQuestionId != null) {
      final update =
          session.proposedAnswerUpdate ?? replyParser.parseAnswer(reply);
      if (update != null) {
        _emit(state.copyWith(answerUpdate: update, draft: null));
      }
      return;
    }
    final draft = session.proposedDraft ?? replyParser.parseTopic(reply);
    if (draft == null) {
      _emit(state.copyWith(draft: null));
    } else if (appendToTopic != null || draft.title != null) {
      _emit(
        state.copyWith(
          draft: TopicDraft(
            draft.title,
            draft.description,
            List.unmodifiable(draft.questions),
          ),
        ),
      );
    }
  }

  Future<ChatSaveOutcome?> applyDraft() async {
    final draft = state.draft;
    if (draft == null || state.draftSaving) return null;
    _emit(state.copyWith(draftSaving: true));
    try {
      final editor = catalogEditor;
      if (editor == null) return ChatSaveOutcome.saveFailed;
      final result = appendToTopic != null
          ? await editor.appendQuestions(appendToTopic!, draft.questions)
          : await editor.createTopic(
              draft.title!,
              draft.description ?? '',
              draft.questions,
            );
      if (!result.isSuccess) return ChatSaveOutcome.saveFailed;
      _emit(state.copyWith(draft: null));
      return ChatSaveOutcome.contentAdded;
    } catch (_) {
      return ChatSaveOutcome.saveFailed;
    } finally {
      _emit(state.copyWith(draftSaving: false));
    }
  }

  Future<ChatSaveOutcome?> replaceAnswer() async {
    final update = state.answerUpdate;
    if (update == null || editQuestionId == null || state.draftSaving) {
      return null;
    }
    _emit(state.copyWith(draftSaving: true));
    try {
      final editor = catalogEditor;
      if (editor == null) return ChatSaveOutcome.saveFailed;
      final result = await editor.editQuestion(
        editQuestionId!,
        update.prompt,
        update.answer,
      );
      if (!result.isSuccess) return ChatSaveOutcome.saveFailed;
      _emit(state.copyWith(answerUpdate: null));
      return ChatSaveOutcome.answerReplaced;
    } catch (_) {
      return ChatSaveOutcome.saveFailed;
    } finally {
      _emit(state.copyWith(draftSaving: false));
    }
  }

  @override
  Future<void> close() {
    _streamInterrupted = _replyInFlight;
    _disposed = true;
    _detachSession();
    return super.close();
  }
}
