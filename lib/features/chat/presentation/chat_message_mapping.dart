// Temporary boundary between the existing streaming provider and history.
import '../../../data/llm_chat_provider.dart';
import '../domain/entities/chat_message.dart';

ChatMessage toHistoryMessage(LlmChatMessage message) => ChatMessage(
  role: message.role == LlmRole.user
      ? ChatMessageRole.user
      : ChatMessageRole.assistant,
  text: message.text,
  failed: message.failed,
  errorKind: message.errorKind,
  errorDetail: message.errorDetail,
);

LlmChatMessage fromHistoryMessage(ChatMessage message) =>
    LlmChatMessage(
        message.role == ChatMessageRole.user ? LlmRole.user : LlmRole.assistant,
        message.text,
        failed: message.failed,
      )
      ..errorKind = message.errorKind
      ..errorDetail = message.errorDetail;
