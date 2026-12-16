import '../entities/topic_draft.dart';

abstract interface class ChatReplyParser {
  TopicDraft? parseTopic(String text);
  AnswerUpdate? parseAnswer(String text);
}
