import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/training/presentation/cubit/topic_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_progress_repository.dart';

void main() {
  test('tracks catalog and progress changes from other consumers', () async {
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final topic = (await catalog.createTopic('Docker', '', [
      ('What is an image?', 'A template.'),
    ])).valueOrNull!;
    final progress = FakeProgressRepository();
    await progress.load();
    final cubit = TopicCubit(catalog, progress, progress, topic.id);
    addTearDown(cubit.close);

    expect(
      (await catalog.editTopic(topic.id, 'Docker updated', '')).isSuccess,
      isTrue,
    );
    expect(cubit.state.topic?.title, 'Docker updated');

    await progress.recordAnswer(topic.questions.single, knewAnswer: true);
    expect(cubit.state.progress.completedIn(cubit.state.topic!), 1);
  });

  test(
    'topic reset is successful and preserves other topic progress',
    () async {
      final catalog = CatalogRepositoryImpl(baseTopics: []);
      final topic = (await catalog.createTopic('Docker', '', [
        ('Image?', 'Template.'),
      ])).valueOrNull!;
      final other = (await catalog.createTopic('Flutter', '', [
        ('Widget?', 'UI building block.'),
      ])).valueOrNull!;
      final progress = FakeProgressRepository();
      await progress.load();
      await progress.recordAnswer(topic.questions.single, knewAnswer: true);
      await progress.recordAnswer(other.questions.single, knewAnswer: false);
      final cubit = TopicCubit(catalog, progress, progress, topic.id);
      addTearDown(cubit.close);

      expect((await cubit.resetTopicProgress()).isSuccess, isTrue);
      expect(cubit.state.progress.completedIn(cubit.state.topic!), 0);
      expect(cubit.state.progress.completedIn(other), 1);
      expect(cubit.state.resetFailed, isFalse);
    },
  );

  test('reports reset persistence failures without claiming success', () async {
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final topic = (await catalog.createTopic('Docker', '', [
      ('Image?', 'Template.'),
    ])).valueOrNull!;
    final progress = FakeProgressRepository();
    await progress.load();
    await progress.recordAnswer(topic.questions.single, knewAnswer: true);
    progress.failSave = true;
    final cubit = TopicCubit(catalog, progress, progress, topic.id);
    addTearDown(cubit.close);

    expect((await cubit.resetTopicProgress()).isFailure, isTrue);
    expect(cubit.state.resetFailed, isTrue);
    expect(cubit.state.progress.completedIn(topic), 1);
  });

  test('reports a topic removed from the current catalog snapshot', () async {
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final topic = (await catalog.createTopic('Docker', '', [])).valueOrNull!;
    final progress = FakeProgressRepository();
    final cubit = TopicCubit(catalog, progress, progress, topic.id);
    addTearDown(cubit.close);

    expect((await catalog.resetCatalog()).isSuccess, isTrue);
    expect(cubit.state.topic, isNull);
  });
}
