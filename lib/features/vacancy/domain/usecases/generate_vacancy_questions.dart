import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../chat/domain/entities/topic_draft.dart';
import '../../../chat/domain/repositories/chat_reply_parser.dart';
import '../../../chat/domain/repositories/chat_session.dart';

enum VacancyGenerationFailureReason { stream, invalidReply }

final class VacancyGenerationFailure extends AppFailure {
  const VacancyGenerationFailure(this.reason)
    : super(AppFailureCode.networkBadResponse);

  final VacancyGenerationFailureReason reason;
}

/// Reads the streamed response before attempting to interpret the proposal.
///
/// Expected provider failures arrive as the typed [ChatStreamFailure];
/// unexpected session programming errors propagate to the caller.
class GenerateVacancyQuestions {
  const GenerateVacancyQuestions(this._parser);

  final ChatReplyParser _parser;

  Future<Result<TopicDraft>> call(ChatSessionPort session, String text) async {
    ChatStreamFailure? streamFailure;
    try {
      await for (final _ in session.send(text)) {}
    } on ChatStreamFailure catch (failure) {
      streamFailure = failure;
    }
    final messages = session.messages;
    if (streamFailure != null || messages.isEmpty || messages.last.failed) {
      return const Failure(
        VacancyGenerationFailure(VacancyGenerationFailureReason.stream),
      );
    }
    final draft = _parser.parseTopic(messages.last.text);
    if (draft == null) {
      return const Failure(
        VacancyGenerationFailure(VacancyGenerationFailureReason.invalidReply),
      );
    }
    return Success(draft);
  }
}
