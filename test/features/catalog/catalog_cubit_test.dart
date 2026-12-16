import 'package:devmate/features/catalog/data/datasources/user_topics_local_datasource.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryUserTopics implements UserTopicsDataSource {
  List<Map<String, dynamic>> stored = [];
  Map<String, List<Map<String, dynamic>>> extraStored = {};
  Map<String, dynamic> overridesStored = {};

  @override
  Future<List<Map<String, dynamic>>> load() async => stored;

  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {
    stored = topics;
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadExtra() async =>
      extraStored;

  @override
  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra) async {
    extraStored = extra;
  }

  @override
  Future<Map<String, dynamic>> loadOverrides() async => overridesStored;

  @override
  Future<void> saveOverrides(Map<String, dynamic> overrides) async {
    overridesStored = overrides;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starts aligned with the repository snapshot', () {
    final repository = CatalogRepositoryImpl();
    final cubit = CatalogCubit(repository);
    addTearDown(cubit.close);

    expect(
      cubit.state.topics.map((topic) => topic.id),
      repository.topics.map((topic) => topic.id),
    );
    expect(cubit.state.topics, isNotEmpty);
    expect(cubit.state.topics.clear, throwsUnsupportedError);
    expect(repository.topics.clear, throwsUnsupportedError);
  });

  test('load() reads persisted user topics into the state', () async {
    final stored = MemoryUserTopics()
      ..stored = [
        {
          'id': 'u-topic-1',
          'title': 'Docker',
          'description': 'Containers',
          'questions': [
            {
              'id': 'u-question-1',
              'prompt': 'What is an image?',
              'answer': 'A filesystem template.',
            },
          ],
        },
      ];
    final repository = CatalogRepositoryImpl(userTopicsRepository: stored);
    final cubit = CatalogCubit(repository);
    addTearDown(cubit.close);
    expect(
      cubit.state.topics.where((topic) => topic.id == 'u-topic-1'),
      isEmpty,
    );

    await cubit.load();

    final docker = cubit.state.topics.where((t) => t.id == 'u-topic-1').single;
    expect(docker.title, 'Docker');
    expect(docker.questions.single.prompt, 'What is an image?');
  });

  test(
    'repository mutations applied after construction refresh the state',
    () async {
      final repository = CatalogRepositoryImpl();
      final cubit = CatalogCubit(repository);
      addTearDown(cubit.close);
      final before = cubit.state.topics.length;

      final added = await repository.addUserTopic('Docker', 'Containers', [
        ('What is an image?', 'A template.'),
      ]);

      expect(cubit.state.topics.length, before + 1);
      expect(
        cubit.state.topics.where((topic) => topic.id == added.id),
        isNotEmpty,
      );
      // The mutation is observable through the state, not just the snapshot.
      expect(
        cubit.state.topics.map((topic) => topic.id),
        repository.topics.map((topic) => topic.id),
      );

      await repository.deleteQuestion(added.questions.single.id);
      await repository.updateTopicMeta(added.id, 'Renamed', 'New description');
      final renamed = cubit.state.topics
          .where((topic) => topic.id == added.id)
          .single;
      expect(renamed.title, 'Renamed');
      expect(renamed.questions, isEmpty);
    },
  );

  test('a failed mutation keeps the previous state', () async {
    final repository = CatalogRepositoryImpl(
      userTopicsRepository: _FailingUserTopics(),
    );
    await repository.load();
    final cubit = CatalogCubit(repository);
    addTearDown(cubit.close);
    final before = cubit.state.topics.length;

    // The storage write failure surfaces from the mutation call and never
    // changes the emitted state.
    await expectLater(
      repository.addUserTopic('Docker', '', []),
      throwsStateError,
    );
    expect(cubit.state.topics.length, before);
  });
}

class _FailingUserTopics extends MemoryUserTopics {
  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {
    throw StateError('storage unavailable');
  }
}
