import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../../catalog/domain/repositories/catalog_editor.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../../chat_history/domain/entities/chat_message.dart';
import '../../../chat_history/domain/repositories/chat_history_access.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import '../../domain/entities/chat_context.dart';
import '../../domain/entities/topic_draft.dart';
import '../../domain/repositories/chat_reply_parser.dart';
import '../../domain/repositories/chat_session.dart';
import '../../domain/repositories/chat_session_factory.dart';
import '../../domain/usecases/apply_chat_draft.dart';
import '../../domain/usecases/initialize_chat_session.dart';
import '../../domain/usecases/send_chat_message.dart';
import 'chat_state.dart';

class ChatCubitParameters {
  const ChatCubitParameters({
    required this.context,
    required this.systemPrompt,
  });

  final ChatContext context;
  final String systemPrompt;
}

@injectable
class ChatCubit extends Cubit<ChatState> {
  ChatCubit(
    @factoryParam ChatCubitParameters parameters, {
    required AiSettingsRepository settingsRepository,
    required ChatSessionFactory sessionFactory,
    required CatalogReader catalog,
    required CatalogEditor catalogEditor,
    required ProgressReader progress,
    required QuestionAnswerRecorder answerRecorder,
    required ChatHistoryAccess historyRepository,
    required this.replyParser,
  }) : context = parameters.context,
       systemPrompt = parameters.systemPrompt,
       _catalog = catalog,
       _initializeSession = InitializeChatSession(
         settingsRepository: settingsRepository,
         sessionFactory: sessionFactory,
         catalog: catalog,
         progress: progress,
         answerRecorder: answerRecorder,
         historyRepository: historyRepository,
       ),
       _sendMessage = SendChatMessage(historyRepository: historyRepository),
       _applyChatDraft = ApplyChatDraft(catalogEditor),
       super(const ChatState());

  final ChatContext context;
  final String systemPrompt;
  final CatalogReader _catalog;
  final ChatReplyParser replyParser;
  final InitializeChatSession _initializeSession;
  final SendChatMessage _sendMessage;
  final ApplyChatDraft _applyChatDraft;

  ChatSessionPort? _session;
  StreamSubscription<ChatSessionEvent>? _sessionEvents;
  bool _replyInFlight = false;
  bool _streamInterrupted = false;
  bool _reloadPending = false;
  bool _disposed = false;
  int _initializationGeneration = 0;

  bool get sessionReady => _session != null;

  String? get appendTopicTitle => context.extensionTopicId == null
      ? null
      : _catalog.topicById(context.extensionTopicId!)?.title ??
            context.extensionTopicId;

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
    final generation = ++_initializationGeneration;
    _emit(state.copyWith(phase: ChatPhase.loading));
    try {
      final result = await _initializeSession(
        context: context,
        systemPrompt: systemPrompt,
      );
      if (_disposed || generation != _initializationGeneration) {
        result.valueOrNull?.session?.dispose();
        return;
      }
      if (result case Failure<InitializedChatSession>(:final failure)) {
        final historyFailed = failure is ChatHistoryInitializationFailure;
        _emit(
          state.copyWith(
            phase: ChatPhase.error,
            historyLoadFailed: historyFailed,
            failure: historyFailed ? null : failure,
          ),
        );
        return;
      }
      final initialized = (result as Success<InitializedChatSession>).value;
      _attachSession(initialized.session);
      _emit(
        state.copyWith(
          phase: ChatPhase.ready,
          configured: initialized.configured,
          historyLoadFailed: false,
          failure: null,
          messages: initialized.messages,
        ),
      );
    } catch (error, stackTrace) {
      if (_disposed || generation != _initializationGeneration) return;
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

  void _attachSession(ChatSessionPort? session) {
    if (session == null) return;
    _session = session;
    _sessionEvents = session.events.listen((event) {
      if (event is ChatSessionUpdated) {
        _emit(state.copyWith(messages: event.messages));
      } else if (event is ChatSessionCompleted) {
        _parseReplyActions(session);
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
    _initializationGeneration++;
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
    _streamInterrupted = false;
    _replyInFlight = true;
    _emit(state.copyWith(streaming: true, persistenceError: false));
    try {
      final result = await _sendMessage(
        context: context,
        session: session,
        prompt: text,
        retry: retry,
        onAccepted: onAccepted,
        isInterrupted: () => _streamInterrupted,
      );
      // Only history persistence trouble is a persistence error; a provider
      // failure is already visible as the failed reply in the transcript.
      _emit(
        state.copyWith(
          persistenceError: result.failureOrNull is StorageFailure,
          streaming: false,
        ),
      );
    } catch (error, stackTrace) {
      // Unexpected session programming errors must not leave the reply
      // in flight: clear the presentation state before propagating.
      _emit(state.copyWith(streaming: false));
      Error.throwWithStackTrace(error, stackTrace);
    } finally {
      _replyInFlight = false;
    }
    if (_reloadPending && !_disposed) {
      _reloadPending = false;
      await reloadSettings();
    }
  }

  void _parseReplyActions(ChatSessionPort session) {
    if (session.messages.isEmpty || session.messages.last.failed) {
      return;
    }
    final reply = session.messages.last.text;
    if (context.editableQuestionId != null) {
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
    } else if (draft.title != null || context.extensionTopicId != null) {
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
      final result = await _applyChatDraft.applyTopicDraft(context, draft);
      if (result.isFailure) return ChatSaveOutcome.saveFailed;
      _emit(state.copyWith(draft: null));
      return ChatSaveOutcome.contentAdded;
    } finally {
      _emit(state.copyWith(draftSaving: false));
    }
  }

  Future<ChatSaveOutcome?> replaceAnswer() async {
    final update = state.answerUpdate;
    if (update == null ||
        context.editableQuestionId == null ||
        state.draftSaving) {
      return null;
    }
    _emit(state.copyWith(draftSaving: true));
    try {
      final result = await _applyChatDraft.replaceAnswer(context, update);
      if (result.isFailure) return ChatSaveOutcome.saveFailed;
      _emit(state.copyWith(answerUpdate: null));
      return ChatSaveOutcome.answerReplaced;
    } finally {
      _emit(state.copyWith(draftSaving: false));
    }
  }

  @override
  Future<void> close() {
    _initializationGeneration++;
    _streamInterrupted = _replyInFlight;
    _disposed = true;
    _detachSession();
    return super.close();
  }
}
