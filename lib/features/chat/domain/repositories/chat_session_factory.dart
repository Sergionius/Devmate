import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../../chat_history/domain/entities/chat_message.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import 'chat_session.dart';

/// Inputs needed to start a provider session; credentials are never Cubit state.
class ChatSessionRequest {
  const ChatSessionRequest({
    required this.settings,
    required this.systemPrompt,
    this.initialMessages = const [],
    this.catalog,
    this.progress,
    this.exaKey = '',
    this.braveKey = '',
    this.tavilyKey = '',
    this.searchProvider = 'exa',
    this.editQuestionId,
    this.completeQuestionId,
    this.answerRecorder,
  });

  final LlmSettings settings;
  final String systemPrompt;
  final List<ChatMessage> initialMessages;
  final CatalogReader? catalog;
  final ProgressReader? progress;
  final String exaKey;
  final String braveKey;
  final String tavilyKey;
  final String searchProvider;
  final String? editQuestionId;
  final String? completeQuestionId;
  final QuestionAnswerRecorder? answerRecorder;
}

abstract interface class ChatSessionFactory {
  ChatSessionPort create(ChatSessionRequest request);
}
