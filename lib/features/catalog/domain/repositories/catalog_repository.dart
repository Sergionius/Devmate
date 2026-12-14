import 'dart:async';

import '../entities/interview_topic.dart';

/// Single source of truth for the interview question catalog.
///
/// The repository owns the composed catalog snapshot: built-in topics,
/// user topics, extra questions, and overrides are already merged in
/// [topics]. Mutations persist first and only then change the snapshot;
/// after every applied change [updates] fires so observers (the
/// presentation CatalogCubit and any other listener) can re-read the
/// snapshot. Mutations are serialized: concurrent calls queue instead of
/// interleaving, so no persisted change is lost.
///
/// Import/export payloads use the `{"version": 1, "topics": [...]}` JSON
/// schema; JSON parsing and validation belong to the Data layer.
abstract interface class CatalogRepository {
  /// Current composed catalog snapshot (built-in + user data merged).
  List<InterviewTopic> get topics;

  /// Observable notification fired after every applied catalog change.
  Stream<void> get updates;

  /// Finds a visible topic by id, or `null` when it does not exist.
  InterviewTopic? topicById(String id);

  /// Whether a topic with this title exists (trimmed, case-insensitive).
  bool hasTitle(String title);

  /// Ids of every question currently visible in the catalog; progress and
  /// AI tools use it to decide which questions still exist.
  Set<String> get knownQuestionIds;

  /// Loads user topics, extra questions and overrides from storage into
  /// the snapshot. A read failure keeps the current in-memory snapshot.
  Future<void> load();

  /// Creates a user topic with a fresh topic id and fresh question ids;
  /// the title is made unique against the visible catalog. Returns the
  /// created topic.
  Future<InterviewTopic> addUserTopic(
    String title,
    String description,
    List<(String prompt, String answer)> questions,
  );

  /// Appends questions with fresh ids to a built-in (as extras) or user
  /// topic. Throws [ArgumentError] when the topic does not exist.
  Future<void> addQuestionsToTopic(
    String topicId,
    List<(String prompt, String answer)> questions,
  );

  /// Edits a question. Built-in questions are stored as overrides (an edit
  /// matching the built-in text removes the override), user questions are
  /// written straight into their topic. Throws [ArgumentError] when the
  /// question does not exist.
  Future<void> updateQuestion(String questionId, String prompt, String answer);

  /// Deletes a question: built-in ones are hidden via overrides, user ones
  /// are removed from their topic.
  Future<void> deleteQuestion(String questionId);

  /// Edits a topic title/description: user topics in place, built-in ones
  /// via overrides.
  Future<void> updateTopicMeta(
    String topicId,
    String title,
    String description,
  );

  /// Serializes the user-owned catalog content (user topics only) to the
  /// version 1 JSON schema.
  String exportJson();

  /// Validates the payload first, then replaces user topics with the
  /// imported ones (fresh ids), clears extras and hides all built-in
  /// questions. Throws [FormatException] without changing anything when
  /// the payload is invalid.
  Future<void> importJson(String source);

  /// Validates a restore payload without applying it. Throws
  /// [FormatException] under the same conditions as [restoreJson].
  void validateRestoreJson(String source);

  /// Restores a catalog payload preserving topic and question ids, so
  /// progress keyed by those ids stays valid. Same replace semantics as
  /// [importJson]; an empty `topics` list is valid and ids are required
  /// and must be unique.
  Future<void> restoreJson(String source);

  /// Adds topics from an import payload without replacing existing data:
  /// topics matching a visible topic by title get their questions
  /// appended, others are created as user topics. Extras, overrides,
  /// built-in topics and existing ids stay untouched. The whole payload is
  /// validated before any change is applied.
  Future<void> addJson(String source);

  /// Clears user topics, extras and overrides, restoring the built-in
  /// catalog.
  Future<void> reset();
}
