/// Describes the purpose and narrowly scoped capabilities of a chat session.
///
/// Localized prompts and other presentation text are supplied separately.
sealed class ChatContext {
  const ChatContext();

  String? get conversationId => null;
  String? get extensionTopicId => null;
  String? get editableQuestionId => null;
  String? get completableQuestionId => null;
  bool get includesProgressTools => true;
}

/// A free-form conversation, optionally backed by a saved history record.
final class FreeConversationContext extends ChatContext {
  const FreeConversationContext({this.chatId});

  final String? chatId;

  @override
  String? get conversationId => chatId;
}

/// A general discussion about a catalog topic.
final class TopicDiscussionContext extends ChatContext {
  const TopicDiscussionContext();

  @override
  bool get includesProgressTools => false;
}

/// A discussion focused on one practice question; only that question may be
/// marked complete or receive a proposed answer edit.
final class QuestionDiscussionContext extends ChatContext {
  const QuestionDiscussionContext({required this.questionId});

  final String questionId;

  @override
  String get editableQuestionId => questionId;

  @override
  String get completableQuestionId => questionId;
}

/// A session for proposing a new catalog topic.
final class NewTopicCreationContext extends ChatContext {
  const NewTopicCreationContext();
}

/// A session for adding questions to an existing topic.
final class TopicExtensionContext extends ChatContext {
  const TopicExtensionContext({required this.topicId});

  final String topicId;

  @override
  String get extensionTopicId => topicId;
}

/// A session for editing the answer to one existing question.
final class QuestionEditingContext extends ChatContext {
  const QuestionEditingContext({required this.questionId});

  final String questionId;

  @override
  String get editableQuestionId => questionId;
}
