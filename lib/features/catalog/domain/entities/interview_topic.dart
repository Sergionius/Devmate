import 'interview_question.dart';

/// An interview topic: a titled group of [InterviewQuestion]s.
///
/// Immutable value object shared by every layer; the composed catalog is a
/// list of these entities where built-in topics, user topics, extra
/// questions, and overrides are already merged.
class InterviewTopic {
  const InterviewTopic(this.id, this.title, this.description, this.questions);

  final String id;
  final String title;
  final String description;
  final List<InterviewQuestion> questions;
}
