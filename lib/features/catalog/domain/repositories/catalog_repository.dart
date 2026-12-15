import '../entities/interview_topic.dart';
import 'catalog_editor.dart';
import 'catalog_reader.dart';
import 'catalog_transfer.dart';

/// Aggregate catalog contract retained for the application-scoped catalog
/// Cubit. New feature dependencies should use a narrower contract instead.
abstract interface class CatalogRepository
    implements CatalogReader, CatalogEditor, CatalogTransfer {
  /// Compatibility loading entry point for the application-owned Cubit.
  Future<void> load();

  Future<InterviewTopic> addUserTopic(
    String title,
    String description,
    List<(String prompt, String answer)> questions,
  );
  Future<void> addQuestionsToTopic(
    String topicId,
    List<(String prompt, String answer)> questions,
  );
  Future<void> updateQuestion(String questionId, String prompt, String answer);
  Future<void> deleteQuestion(String questionId);
  Future<void> updateTopicMeta(
    String topicId,
    String title,
    String description,
  );

  Future<void> reset();
}
