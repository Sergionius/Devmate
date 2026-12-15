import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../chat_history/data/mappers/chat_message_mapper.dart';
import '../../domain/repositories/chat_session.dart';
import '../../domain/repositories/chat_session_factory.dart';
import '../datasources/chat_tools.dart';
import '../datasources/llm_chat_provider.dart';
import 'legacy_chat_session_adapter.dart';

class ChatSessionFactoryImpl implements ChatSessionFactory {
  const ChatSessionFactoryImpl({this.legacySessionFactory});

  /// Temporary bridge for callers that supply a custom legacy session.
  final ChatSession Function(LlmSettings settings, String systemPrompt)?
  legacySessionFactory;

  @override
  ChatSessionPort create(ChatSessionRequest request) {
    final custom = legacySessionFactory;
    if (custom != null) {
      return LegacyChatSessionAdapter(
        custom(request.settings, request.systemPrompt),
      );
    }
    final provider = OpenAiCompatibleProvider(
      settings: request.settings,
      systemPrompt: request.systemPrompt,
      initialHistory: request.initialMessages.map(toLegacyMessage).toList(),
      tools: ChatTools(
        catalog: request.catalog,
        progress: request.progress,
        exaKey: request.exaKey,
        braveKey: request.braveKey,
        tavilyKey: request.tavilyKey,
        searchProvider: request.searchProvider,
        allowedEditQuestionId: request.editQuestionId,
        allowedCompleteQuestionId: request.completeQuestion == null
            ? null
            : request.editQuestionId,
        completeQuestion: request.completeQuestion,
      ),
    );
    return LegacyChatSessionAdapter(provider);
  }
}
