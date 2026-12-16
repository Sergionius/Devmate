import '../../../catalog/domain/entities/interview_topic.dart';

/// Where a practice session should open: a catalog [topic] and the
/// [index] of the question to show first.
class PracticeTarget {
  const PracticeTarget(this.topic, this.index);

  final InterviewTopic topic;
  final int index;
}
