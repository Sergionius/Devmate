import '../../../../core/errors/app_failure.dart';

import '../../../../core/result/result.dart';
import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../ai_settings/domain/entities/search_configuration.dart';
import '../../../ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../../chat_history/domain/entities/chat_message.dart';
import '../../../chat_history/domain/repositories/chat_history_access.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import '../entities/chat_context.dart';
import '../repositories/chat_session.dart';
import '../repositories/chat_session_factory.dart';

/// Why a saved conversation could not be initialized.
enum ChatHistoryInitializationCause { missingConversation, unavailable }

/// A safe, typed failure loading a saved conversation before chat starts.
final class ChatHistoryInitializationFailure extends AppFailure {
  const ChatHistoryInitializationFailure(this.cause)
    : super(AppFailureCode.storageRead);

  final ChatHistoryInitializationCause cause;
}

/// The session and immutable initial snapshot produced during initialization.
class InitializedChatSession {
  InitializedChatSession({
    required this.configured,
    required Iterable<ChatMessage> messages,
    this.session,
  }) : messages = List.unmodifiable(messages);

  final bool configured;
  final List<ChatMessage> messages;
  final ChatSessionPort? session;
}

/// Resolves current settings, loads saved history when requested, and creates
/// the provider session without exposing settings or credentials to Cubit state.
class InitializeChatSession {
  const InitializeChatSession({
    required this.settingsRepository,
    required this.sessionFactory,
    this.catalog,
    this.progress,
    this.answerRecorder,
    this.historyRepository,
  });

  final AiSettingsRepository settingsRepository;
  final ChatSessionFactory sessionFactory;
  final CatalogReader? catalog;
  final ProgressReader? progress;
  final QuestionAnswerRecorder? answerRecorder;
  final ChatHistoryAccess? historyRepository;

  Future<Result<InitializedChatSession>> call({
    required ChatContext context,
    required String systemPrompt,
  }) async {
    final settingsResult = await settingsRepository.load();
    if (settingsResult case Failure<LlmSettings>(:final failure)) {
      return Result.failure(failure);
    }
    final settings = (settingsResult as Success<LlmSettings>).value;

    final searchResult = await settingsRepository.loadSearchConfiguration();
    if (searchResult case Failure<SearchConfiguration>(:final failure)) {
      return Result.failure(failure);
    }
    final search = (searchResult as Success<SearchConfiguration>).value;

    var messages = const <ChatMessage>[];
    final conversationId = context.conversationId;
    if (conversationId != null) {
      final history = historyRepository;
      if (history == null) {
        return const Result.failure(
          ChatHistoryInitializationFailure(
            ChatHistoryInitializationCause.unavailable,
          ),
        );
      }
      try {
        final conversation = await history.get(conversationId);
        if (conversation.isFailure) {
          return const Result.failure(
            ChatHistoryInitializationFailure(
              ChatHistoryInitializationCause.unavailable,
            ),
          );
        }
        if (conversation.valueOrNull == null) {
          return const Result.failure(
            ChatHistoryInitializationFailure(
              ChatHistoryInitializationCause.missingConversation,
            ),
          );
        }
        final loaded = await history.loadMessages(conversationId);
        if (loaded.isFailure) {
          return const Result.failure(
            ChatHistoryInitializationFailure(
              ChatHistoryInitializationCause.unavailable,
            ),
          );
        }
        messages = loaded.valueOrNull!;
      } on Exception {
        return const Result.failure(
          ChatHistoryInitializationFailure(
            ChatHistoryInitializationCause.unavailable,
          ),
        );
      }
    }

    final session = settings.isConfigured
        ? sessionFactory.create(
            ChatSessionRequest(
              settings: settings,
              systemPrompt: systemPrompt,
              context: context,
              initialMessages: messages,
              catalog: catalog,
              progress: context.includesProgressTools ? progress : null,
              searchConfiguration: search,
              answerRecorder: context.completableQuestionId == null
                  ? null
                  : answerRecorder,
            ),
          )
        : null;
    return Result.success(
      InitializedChatSession(
        configured: settings.isConfigured,
        messages: session?.messages ?? messages,
        session: session,
      ),
    );
  }
}
