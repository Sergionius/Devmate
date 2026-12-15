import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../ai_settings/domain/entities/llm_error_kind.dart';
import '../../../chat_history/domain/entities/chat_message.dart';
import '../../../chat_history/domain/repositories/chat_history_access.dart';
import '../entities/chat_context.dart';
import '../repositories/chat_session.dart';

/// Persists pending/final turns around a streaming provider request.
class SendChatMessage {
  const SendChatMessage({this.historyRepository});

  final ChatHistoryAccess? historyRepository;

  Future<Result<void>> call({
    required ChatContext context,
    required ChatSessionPort session,
    required String prompt,
    bool retry = false,
    void Function()? onAccepted,
    bool Function()? isInterrupted,
  }) async {
    final history = historyRepository;
    final conversationId = context.conversationId;
    if (!retry && conversationId != null) {
      if (history == null) {
        return const Result.failure(StorageFailure.write());
      }
      try {
        final pending = <ChatMessage>[
          ...session.messages,
          ChatMessage(role: ChatMessageRole.user, text: prompt),
          const ChatMessage(
            role: ChatMessageRole.assistant,
            text: '',
            failed: true,
            errorKind: LlmErrorKind.interrupted,
          ),
        ];
        final result = await history.saveMessages(conversationId, pending);
        if (result.isFailure) return result;
      } on Exception {
        return const Result.failure(StorageFailure.write());
      }
    }
    onAccepted?.call();

    try {
      await for (final _ in session.send(prompt, retry: retry)) {}
    } catch (_) {
      // Provider failures are reflected by the session's immutable message.
    }

    if (history == null || conversationId == null) {
      return Result.voidSuccess();
    }

    final interrupted = isInterrupted?.call() ?? false;
    var messages = session.messages;
    if (interrupted &&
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
      if (interrupted) {
        final result = await history.saveInterruptedIfPending(
          conversationId,
          messages,
        );
        if (result.isFailure) return Result.failure(result.failureOrNull!);
      } else {
        final result = await history.saveMessages(conversationId, messages);
        if (result.isFailure) return result;
      }
      return Result.voidSuccess();
    } on Exception {
      return const Result.failure(StorageFailure.write());
    }
  }
}
