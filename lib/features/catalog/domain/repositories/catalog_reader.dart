import '../../../../core/result/result.dart';
import '../entities/catalog_snapshot.dart';
import '../entities/interview_topic.dart';

/// Read-only access to the current immutable, composed catalog snapshot.
abstract interface class CatalogReader {
  List<InterviewTopic> get topics;
  CatalogSnapshot get snapshot;
  Stream<void> get updates;
  InterviewTopic? topicById(String id);
  bool hasTitle(String title);
  Set<String> get knownQuestionIds;
  Future<Result<void>> loadSnapshot();
}
