import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../ai_settings/domain/entities/search_configuration.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../../chat_history/domain/entities/chat_message.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import '../entities/chat_context.dart';
import 'chat_session.dart';

/// Inputs needed to start a provider session; credentials are never Cubit state.
class ChatSessionRequest {
  const ChatSessionRequest({
    required this.settings,
    required this.systemPrompt,
    required this.context,
    this.initialMessages = const [],
    this.catalog,
    this.progress,
    this.searchConfiguration = const SearchConfiguration(),
    this.answerRecorder,
  });

  final LlmSettings settings;
  final String systemPrompt;
  final ChatContext context;
  final List<ChatMessage> initialMessages;
  final CatalogReader? catalog;
  final ProgressReader? progress;
  final SearchConfiguration searchConfiguration;
  final QuestionAnswerRecorder? answerRecorder;
}

abstract interface class ChatSessionFactory {
  ChatSessionPort create(ChatSessionRequest request);
}
