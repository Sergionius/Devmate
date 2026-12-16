import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../ai_settings/domain/entities/llm_error_kind.dart';
import '../../../chat_history/domain/entities/chat_message.dart';
import '../../../chat_history/domain/repositories/chat_history_access.dart';
import '../entities/chat_context.dart';
import '../repositories/chat_session.dart';

/// Persists pending/final turns around a streaming provider request.
///
/// Send outcomes are fully typed:
///
/// - Expected provider failures arrive as a thrown [ChatStreamFailure] after
///   the session emitted `ChatSessionFailed` and published the failed
///   immutable message snapshot; the transcript already shows the classified
///   error. The failure is also returned as the operation result so an
///   absent chat history cannot turn it into a successful send.
/// - Interrupted generation is not a failure: when [isInterrupted] reports
///   true, the pending assistant message is replaced with an interrupted
///   marker through `saveInterruptedIfPending`.
/// - History persistence trouble returns the typed storage failure so
///   callers can distinguish save problems from provider problems.
/// - Any other thrown object is an unexpected session programming error
///   (misuse or a broken session) and propagates with its original stack
///   trace.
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

    ChatStreamFailure? streamFailure;
    try {
      await for (final _ in session.send(prompt, retry: retry)) {}
    } on ChatStreamFailure catch (failure) {
      // Expected provider failure: represented by the failed message
      // snapshot and the ChatSessionFailed event; reported as the result.
      streamFailure = failure;
    }
    // Interruption is decided after the stream ended: the owner can close
    // or cancel the session while the reply is in flight.
    final interrupted = isInterrupted?.call() ?? false;
    if (streamFailure == null && !interrupted) {
      // A session can also complete normally with the failure represented
      // only in the immutable snapshot (for example an empty reply): such a
      // provider failure must not become a successful send.
      final streamed = session.messages;
      if (streamed.isNotEmpty &&
          streamed.last.role == ChatMessageRole.assistant &&
          streamed.last.failed) {
        streamFailure = const ChatStreamFailure();
      }
    }

    if (history == null || conversationId == null) {
      if (streamFailure != null) return Result.failure(streamFailure);
      return Result.voidSuccess();
    }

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
        if (result case Failure<void>(:final failure)) {
          return Result.failure(failure);
        }
      } else {
        final result = await history.saveMessages(conversationId, messages);
        if (result.isFailure) return result;
      }
    } on Exception {
      return const Result.failure(StorageFailure.write());
    }
    // Persistence trouble outranks reporting the provider failure: the
    // failed snapshot already shows it, while the save problem is actionable.
    if (streamFailure != null) return Result.failure(streamFailure);
    return Result.voidSuccess();
  }
}
