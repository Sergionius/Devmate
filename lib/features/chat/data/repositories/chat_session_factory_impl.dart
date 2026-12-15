import 'package:injectable/injectable.dart';

import '../../../chat_history/data/mappers/chat_message_mapper.dart';
import '../../domain/repositories/chat_session.dart';
import '../../domain/repositories/chat_session_factory.dart';
import '../datasources/chat_tools.dart';
import '../datasources/llm_chat_provider.dart';
import 'provider_chat_session.dart';

@LazySingleton(as: ChatSessionFactory)
class ChatSessionFactoryImpl implements ChatSessionFactory {
  const ChatSessionFactoryImpl();

  @override
  ChatSessionPort create(ChatSessionRequest request) {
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
    return ProviderChatSession(provider);
  }
}
