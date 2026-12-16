import 'package:injectable/injectable.dart';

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
@injectable
class GenerateVacancyQuestions {
  const GenerateVacancyQuestions(this._parser);

  final ChatReplyParser _parser;

  Future<Result<TopicDraft>> call(ChatSessionPort session, String text) async {
    try {
      await for (final _ in session.send(text)) {}
      final messages = session.messages;
      if (messages.isEmpty || messages.last.failed) {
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
    } on Exception {
      return const Failure(
        VacancyGenerationFailure(VacancyGenerationFailureReason.stream),
      );
    }
  }
}
