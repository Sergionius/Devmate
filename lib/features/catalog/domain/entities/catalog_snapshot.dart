import 'interview_topic.dart';

/// Immutable visible catalog content used by backup and restore flows.
class CatalogSnapshot {
  CatalogSnapshot(Iterable<InterviewTopic> topics)
    : topics = List.unmodifiable(topics);

  final List<InterviewTopic> topics;
}
