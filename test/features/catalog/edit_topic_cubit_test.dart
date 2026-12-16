import 'dart:async';

import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_editor.dart';
import 'package:devmate/features/catalog/presentation/cubit/edit_topic_cubit.dart';
import 'package:devmate/features/catalog/presentation/cubit/edit_topic_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CatalogRepositoryImpl catalog;
  late InterviewTopic topic;

  setUp(() async {
    catalog = CatalogRepositoryImpl();
    topic = (await catalog.createTopic('Docker', 'Containers', [
      ('What is an image?', 'A template.'),
    ])).valueOrNull!;
  });

  test(
    'tracks the topic snapshot and observes changes from other consumers',
    () async {
      final cubit = EditTopicCubit(catalog, catalog, topic.id);
      addTearDown(cubit.close);

      expect(cubit.state.topic?.title, 'Docker');
      expect(
        (await catalog.editTopic(
          topic.id,
          'Docker 2',
          'Updated elsewhere',
        )).isSuccess,
        isTrue,
      );

      expect(cubit.state.topic?.title, 'Docker 2');
      expect(cubit.state.topic?.description, 'Updated elsewhere');
    },
  );

  test(
    'rejects duplicate titles and invalid question input in state',
    () async {
      expect((await catalog.createTopic('Flutter', '', [])).isSuccess, isTrue);
      final cubit = EditTopicCubit(catalog, catalog, topic.id);
      addTearDown(cubit.close);

      final duplicate = await cubit.saveMetadata(' flutter ', '');
      expect(duplicate.isFailure, isTrue);
      expect(cubit.state.issue, EditTopicIssue.duplicateTitle);

      final invalid = await cubit.addQuestion('  ', 'answer');
      expect(invalid.failureOrNull, isA<ValidationFailure>());
      expect(cubit.state.issue, EditTopicIssue.validation);
      expect(cubit.state.topic?.questions, hasLength(1));
    },
  );

  test('reports missing topics without attempting an edit', () async {
    final cubit = EditTopicCubit(catalog, catalog, 'missing');
    addTearDown(cubit.close);

    expect(cubit.state.topic, isNull);
    final result = await cubit.saveMetadata('Renamed', '');

    expect(result.failureOrNull, isA<ValidationFailure>());
    expect(cubit.state.issue, EditTopicIssue.missingTopic);
  });

  test(
    'maps persistence failures to explicit state and keeps the snapshot',
    () async {
      final editor = _FailingEditor(catalog);
      final cubit = EditTopicCubit(catalog, editor, topic.id);
      addTearDown(cubit.close);

      final result = await cubit.saveMetadata('Changed', '');

      expect(result.failureOrNull, isA<StorageFailure>());
      expect(cubit.state.issue, EditTopicIssue.persistence);
      expect(cubit.state.topic?.title, 'Docker');

      expect(
        (await catalog.editTopic(topic.id, 'Externally changed', '')).isSuccess,
        isTrue,
      );
      expect(cubit.state.issue, EditTopicIssue.persistence);
      expect(cubit.state.topic?.title, 'Externally changed');
    },
  );

  test('rejects a second operation while the first is pending', () async {
    final editor = _BlockingEditor(catalog);
    final cubit = EditTopicCubit(catalog, editor, topic.id);
    addTearDown(cubit.close);

    final first = cubit.saveMetadata('Changed', '');
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.activeOperation, EditTopicOperation.metadata);

    final second = await cubit.saveMetadata('Another title', '');
    expect(second.failureOrNull, isA<CancellationFailure>());
    expect(cubit.state.issue, EditTopicIssue.duplicateOperation);

    editor.release.complete();
    expect((await first).isSuccess, isTrue);
    expect(cubit.state.isBusy, isFalse);
    expect(cubit.state.topic?.title, 'Changed');
  });
}

class _FailingEditor implements CatalogEditor {
  _FailingEditor(this.delegate);

  final CatalogEditor delegate;

  @override
  Future<Result<void>> appendQuestions(
    String topicId,
    List<(String prompt, String answer)> questions,
  ) => delegate.appendQuestions(topicId, questions);

  @override
  Future<Result<InterviewTopic>> createTopic(
    String title,
    String description,
    List<(String prompt, String answer)> questions,
  ) => delegate.createTopic(title, description, questions);

  @override
  Future<Result<void>> editQuestion(
    String questionId,
    String prompt,
    String answer,
  ) => delegate.editQuestion(questionId, prompt, answer);

  @override
  Future<Result<void>> editTopic(
    String topicId,
    String title,
    String description,
  ) async => const Result.failure(StorageFailure.write());

  @override
  Future<Result<void>> removeQuestion(String questionId) =>
      delegate.removeQuestion(questionId);
}

class _BlockingEditor extends _FailingEditor {
  _BlockingEditor(super.delegate);

  final release = Completer<void>();

  @override
  Future<Result<void>> editTopic(
    String topicId,
    String title,
    String description,
  ) async {
    await release.future;
    return delegate.editTopic(topicId, title, description);
  }
}
