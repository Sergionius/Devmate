import '../entities/interview_topic.dart';
import 'catalog_editor.dart';
import 'catalog_reader.dart';
import 'catalog_transfer.dart';

/// Aggregate catalog contract retained for the application-scoped catalog
/// Cubit. New feature dependencies should use a narrower contract instead.
///
/// All operations inherited from [CatalogReader], [CatalogEditor], and
/// [CatalogTransfer] — including the legacy methods below — respect the
/// repository initialization barrier: against a persistent catalog that was
/// never successfully loaded ([CatalogInitialization.unread] or
/// [CatalogInitialization.failed]) mutations, transfers, resets, and
/// exports are rejected instead of operating on unread storage, and the
/// typed loading entry point is [CatalogReader.loadSnapshot].
abstract interface class CatalogRepository
    implements CatalogReader, CatalogEditor, CatalogTransfer {
  /// Compatibility loading entry point that discards the typed result.
  ///
  /// Observers of initialization success or failure must use
  /// [CatalogReader.loadSnapshot] instead; this wrapper never throws for a
  /// failed read and the repository rejects mutations until a retry via
  /// [CatalogReader.loadSnapshot] succeeds.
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
