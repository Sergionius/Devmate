import 'package:devmate/features/backup/domain/entities/backup_document.dart';
import 'package:devmate/features/catalog/domain/entities/catalog_overrides.dart';
import 'package:devmate/features/catalog/domain/entities/catalog_snapshot.dart';
import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/chat/domain/entities/topic_draft.dart';
import 'package:devmate/features/search/domain/usecases/search_catalog.dart';
import 'package:devmate/features/settings/domain/entities/app_preferences.dart';
import 'package:devmate/features/training/domain/entities/training_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('topic copies and protects the input question list', () {
    final questions = <InterviewQuestion>[
      const InterviewQuestion('q1', 'Prompt', 'Answer'),
    ];
    final topic = InterviewTopic('t1', 'Topic', '', questions);

    questions.clear();
    expect(topic.questions, hasLength(1));
    expect(topic.questions.clear, throwsUnsupportedError);
  });

  test('catalog overrides copy and protect all input collections', () {
    final questionEdits = <String, (String, String)>{'q1': ('p', 'a')};
    final deleted = <String>{'q2'};
    final topicEdits = <String, (String, String)>{'t1': ('title', 'desc')};
    final overrides = CatalogOverrides(
      questionEdits: questionEdits,
      deletedQuestionIds: deleted,
      topicEdits: topicEdits,
    );

    questionEdits.clear();
    deleted.clear();
    topicEdits.clear();
    expect(overrides.questionEdits, contains('q1'));
    expect(overrides.deletedQuestionIds, contains('q2'));
    expect(overrides.topicEdits, contains('t1'));
    expect(overrides.questionEdits.clear, throwsUnsupportedError);
    expect(overrides.deletedQuestionIds.clear, throwsUnsupportedError);
    expect(overrides.topicEdits.clear, throwsUnsupportedError);
  });

  test('training progress owns an immutable score snapshot', () {
    final scores = <String, int>{'q1': 5};
    final progress = TrainingProgress(initialScores: scores);

    scores['q1'] = 10;
    expect(progress.scoreFor(const InterviewQuestion('q1', '', '')), 5);
    expect(() => progress.scores['q2'] = 10, throwsUnsupportedError);
  });

  test('topic drafts and search results protect their lists', () {
    final questions = <(String, String)>[('p', 'a')];
    final draft = TopicDraft('title', '', questions);
    final topics = <InterviewTopic>[InterviewTopic('t1', 'title', '', [])];
    final results = CatalogSearchResults(topics, const []);

    questions.clear();
    topics.clear();
    expect(draft.questions, hasLength(1));
    expect(results.topics, hasLength(1));
    expect(draft.questions.clear, throwsUnsupportedError);
    expect(results.topics.clear, throwsUnsupportedError);
    expect(results.questions.clear, throwsUnsupportedError);
  });

  test('backup document uses typed immutable preference values', () {
    const preferences = AppPreferencesBackup(
      language: AppLanguage.english,
      theme: AppThemePreference.light,
      aiDisabled: true,
    );
    final backup = BackupDocument(
      catalog: CatalogSnapshot([]),
      scores: const {},
      preferences: preferences,
    );

    expect(backup.preferences, same(preferences));
    expect(backup.preferences?.language, AppLanguage.english);
    expect(backup.preferences?.theme, AppThemePreference.light);
    expect(backup.preferences?.aiDisabled, isTrue);
  });
}
