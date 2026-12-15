import '../../../chat_history/domain/entities/chat_message.dart';
import '../datasources/llm_chat_provider.dart';

ChatMessage toChatMessage(LlmChatMessage message) => ChatMessage(
  role: message.role == LlmRole.user
      ? ChatMessageRole.user
      : ChatMessageRole.assistant,
  text: message.text,
  failed: message.failed,
  errorKind: message.errorKind,
  errorDetail: message.errorDetail,
);

LlmChatMessage toProviderMessage(ChatMessage message) =>
    LlmChatMessage(
        message.role == ChatMessageRole.user ? LlmRole.user : LlmRole.assistant,
        message.text,
        failed: message.failed,
      )
      ..errorKind = message.errorKind
      ..errorDetail = message.errorDetail;
