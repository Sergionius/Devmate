import 'dart:collection';

import 'interview_question.dart';

/// An interview topic: a titled group of [InterviewQuestion]s.
///
/// The question list is defensively copied and cannot be changed after
/// construction, so published catalog snapshots remain stable.
class InterviewTopic {
  InterviewTopic(
    this.id,
    this.title,
    this.description,
    Iterable<InterviewQuestion> questions,
  ) : questions = UnmodifiableListView(List.of(questions));

  final String id;
  final String title;
  final String description;
  final List<InterviewQuestion> questions;
}
