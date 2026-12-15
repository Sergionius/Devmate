class TopicDraft {
  const TopicDraft(this.title, this.description, this.questions);

  final String? title;
  final String? description;
  final List<(String prompt, String answer)> questions;
}

class AnswerUpdate {
  const AnswerUpdate(this.prompt, this.answer);

  final String prompt;
  final String answer;
}
