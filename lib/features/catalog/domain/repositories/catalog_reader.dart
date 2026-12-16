import '../../../../core/result/result.dart';
import '../entities/catalog_snapshot.dart';
import '../entities/interview_topic.dart';

/// Lifecycle of the persisted catalog snapshot inside a catalog repository.
///
/// The three states keep destructive operations away from storage content
/// that was never read successfully:
///
/// - [unread]: no `loadSnapshot()` has completed yet. The composed snapshot
///   only reflects built-in topics and must not be mutated, exported, or
///   reset because persisted user data has not been read.
/// - [failed]: the initial `loadSnapshot()` read failed. The published
///   snapshot is still not authoritative; storage content is untouched and
///   mutations remain rejected until an explicit retry succeeds.
/// - [loaded]: `loadSnapshot()` returned success at least once. The snapshot
///   includes persisted user topics, extra questions, and overrides, so
///   mutations and transfers operate on real data. A later failing refresh
///   keeps the last successfully loaded snapshot and stays [loaded].
enum CatalogInitialization { unread, failed, loaded }

/// Read-only access to the current immutable, composed catalog snapshot.
abstract interface class CatalogReader {
  List<InterviewTopic> get topics;
  CatalogSnapshot get snapshot;
  Stream<void> get updates;
  InterviewTopic? topicById(String id);
  bool hasTitle(String title);
  Set<String> get knownQuestionIds;

  /// Initialization state of the snapshot published by this repository.
  ///
  /// Intentionally in-memory repositories (used by isolated tests) are
  /// [CatalogInitialization.loaded] from construction; persistent
  /// repositories start [CatalogInitialization.unread].
  CatalogInitialization get initialization;

  /// Typed catalog loading: reads user topics, extra questions, and
  /// overrides from storage and publishes a new snapshot only when every
  /// read succeeded.
  ///
  /// This is also the explicit retry operation: calling it again after a
  /// failure performs a fresh read and, on success, transitions the
  /// repository to [CatalogInitialization.loaded]. A failed refresh after a
  /// successful load preserves the previously published snapshot.
  Future<Result<void>> loadSnapshot();
}
