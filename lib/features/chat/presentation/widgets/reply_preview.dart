import '../../domain/entities/topic_draft.dart';
import '../../domain/repositories/chat_reply_parser.dart';

String? replyPreviewMarkdown(String text, ChatReplyParser parser) {
  var candidate = text.trim();
  final fenced = RegExp(
    r'^```(?:json)?\s*(.*)\s*```$',
    dotAll: true,
    caseSensitive: false,
  ).firstMatch(candidate);
  if (fenced != null) candidate = fenced.group(1)!.trim();
  if (!candidate.startsWith('{') || !candidate.endsWith('}')) return null;
  final draft = parser.parseTopic(candidate);
  if (draft != null) return topicDraftPreviewMarkdown(draft);
  final update = parser.parseAnswer(candidate);
  if (update != null) return answerUpdatePreviewMarkdown(update);
  return null;
}

String topicDraftPreviewMarkdown(TopicDraft draft) {
  final buffer = StringBuffer();
  final title = draft.title;
  if (title != null && title.isNotEmpty) buffer.writeln('### $title');
  final description = draft.description;
  if (description != null && description.isNotEmpty) {
    buffer
      ..writeln(description)
      ..writeln();
  }
  for (var i = 0; i < draft.questions.length; i++) {
    final (prompt, answer) = draft.questions[i];
    buffer
      ..writeln('**${i + 1}. $prompt**')
      ..writeln()
      ..writeln(answer);
    if (i != draft.questions.length - 1) buffer.writeln();
  }
  return buffer.toString().trim();
}

String answerUpdatePreviewMarkdown(AnswerUpdate update) =>
    '**${update.prompt}**\n\n${update.answer}';
