import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../catalog/domain/repositories/catalog_repository.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import '../entities/chat_message.dart';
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
    this.completeQuestion,
  });

  final LlmSettings settings;
  final String systemPrompt;
  final List<ChatMessage> initialMessages;
  final CatalogRepository? catalog;
  final ProgressRepository? progress;
  final String exaKey;
  final String braveKey;
  final String tavilyKey;
  final String searchProvider;
  final String? editQuestionId;
  final Future<bool> Function()? completeQuestion;
}

abstract interface class ChatSessionFactory {
  ChatSessionPort create(ChatSessionRequest request);
}
