import 'package:devmate/features/catalog/data/datasources/user_topics_local_datasource.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/home/presentation/cubit/home_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_progress_repository.dart';

void main() {
  test(
    'tracks catalog and progress changes from shared repositories',
    () async {
      final catalog = CatalogRepositoryImpl(baseTopics: []);
      final progress = FakeProgressRepository();
      final topic = (await catalog.createTopic('Docker', '', [
        ('What is an image?', 'A template.'),
      ])).valueOrNull!;
      await progress.load();
      final cubit = HomeCubit(catalog, catalog, progress);
      addTearDown(cubit.close);

      expect(cubit.state.topics.single.id, topic.id);
      expect(cubit.state.progress.completed, 0);

      expect(
        (await catalog.editTopic(topic.id, 'Docker updated', '')).isSuccess,
        isTrue,
      );
      expect(cubit.state.topics.single.title, 'Docker updated');

      await progress.recordAnswer(topic.questions.single, knewAnswer: true);
      expect(cubit.state.progress.completedIn(cubit.state.topics.single), 1);
      expect(cubit.state.progress.points, 10);
    },
  );

  test('surfaces progress loading errors and retries', () async {
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final progress = FakeProgressRepository(failLoad: true);
    final cubit = HomeCubit(catalog, catalog, progress);
    addTearDown(cubit.close);

    expect((await cubit.loadProgress()).isFailure, isTrue);
    expect(cubit.state.progressLoading, isFalse);
    expect(cubit.state.progressLoadFailed, isTrue);

    progress.failLoad = false;
    expect((await cubit.loadProgress()).isSuccess, isTrue);
    expect(cubit.state.progressLoading, isFalse);
    expect(cubit.state.progressLoadFailed, isFalse);
  });

  test(
    'loadProgress shares initialization without rereading storage',
    () async {
      final catalog = CatalogRepositoryImpl(baseTopics: []);
      final progress = FakeProgressRepository()..stored = {'q1': 5};
      await progress.ensureInitialized();
      final cubit = HomeCubit(catalog, catalog, progress);
      addTearDown(cubit.close);

      // The idempotent initialization request returns the existing result;
      // Home presents its loading state without issuing a second read.
      expect((await cubit.loadProgress()).isSuccess, isTrue);
      expect(cubit.state.progressLoading, isFalse);
      expect(cubit.state.progressLoadFailed, isFalse);
      expect(cubit.state.progress.points, 5);
      expect(progress.loadCalls, 1);
    },
  );

  test('creates a topic through its editor command', () async {
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final progress = FakeProgressRepository();
    final cubit = HomeCubit(catalog, catalog, progress);
    addTearDown(cubit.close);

    final result = await cubit.createTopic('Docker', 'Containers');

    expect(result.valueOrNull?.title, 'Docker');
    expect(cubit.state.topics.single.title, 'Docker');
    expect(cubit.state.creatingTopic, isFalse);
    expect(cubit.state.topicCreationFailed, isFalse);
  });

  test('reports topic creation persistence failure', () async {
    final catalog = CatalogRepositoryImpl(
      baseTopics: [],
      userTopicsRepository: _FailingUserTopics(),
    );
    // The initial load succeeds; the failure is in persistence.
    expect((await catalog.loadSnapshot()).isSuccess, isTrue);
    final progress = FakeProgressRepository();
    final cubit = HomeCubit(catalog, catalog, progress);
    addTearDown(cubit.close);

    final result = await cubit.createTopic('Docker', 'Containers');

    expect(result.isFailure, isTrue);
    expect(cubit.state.topicCreationFailed, isTrue);
    expect(cubit.state.creatingTopic, isFalse);
    expect(cubit.state.topics, isEmpty);
  });
}

class _FailingUserTopics implements UserTopicsDataSource {
  @override
  Future<List<Map<String, dynamic>>> load() async => const [];

  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {
    throw Exception('save failed');
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadExtra() async => const {};

  @override
  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra) async {
    throw Exception('save failed');
  }

  @override
  Future<Map<String, dynamic>> loadOverrides() async => const {};

  @override
  Future<void> saveOverrides(Map<String, dynamic> overrides) async {
    throw Exception('save failed');
  }
}
