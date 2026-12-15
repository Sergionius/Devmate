import 'package:injectable/injectable.dart';

import '../../domain/repositories/chat_reply_parser.dart';
import '../datasources/topic_draft_parser.dart';

@LazySingleton(as: ChatReplyParser)
class ChatReplyParserImpl implements ChatReplyParser {
  const ChatReplyParserImpl();

  @override
  TopicDraft? parseTopic(String text) => parseTopicDraft(text);

  @override
  AnswerUpdate? parseAnswer(String text) => parseAnswerUpdate(text);
}
