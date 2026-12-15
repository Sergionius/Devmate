import '../../../chat/domain/entities/topic_draft.dart';
import '../../../chat/domain/repositories/chat_reply_parser.dart';
import '../../../chat/domain/repositories/chat_session.dart';

/// Reads the streamed response before attempting to interpret the proposal.
class GenerateVacancyQuestions {
  const GenerateVacancyQuestions(this._parser);

  final ChatReplyParser _parser;

  Future<TopicDraft?> call(ChatSessionPort session, String text) async {
    await for (final _ in session.send(text)) {}
    final messages = session.messages;
    if (messages.isEmpty || messages.last.failed) {
      throw StateError('Vacancy generation failed');
    }
    return _parser.parseTopic(messages.last.text);
  }
}
