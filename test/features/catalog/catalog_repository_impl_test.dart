import 'package:devmate/features/catalog/data/datasources/user_topics_local_datasource.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_reader.dart';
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

class _FailingUserTopics extends MemoryUserTopics {
  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {
    throw StateError('storage unavailable');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('applied mutations notify updates observers', () async {
    final repository = CatalogRepositoryImpl(
      userTopicsRepository: MemoryUserTopics(),
    );
    addTearDown(repository.dispose);
    expect((await repository.loadSnapshot()).isSuccess, isTrue);

    // The initial publication is not an applied mutation; observers only
    // count changes after they subscribed.
    var notifications = 0;
    final subscription = repository.updates.listen((_) => notifications++);
    addTearDown(subscription.cancel);

    final created = await repository.createTopic('Docker', 'Containers', [
      ('What is an image?', 'A template.'),
    ]);
    expect(created.isSuccess, isTrue);
    final topic = created.valueOrNull!;

    // Every applied change fires the observable stream so observers re-read
    // the snapshot; persistence failures never reach this point.
    expect(notifications, 1);
    expect(
      repository.topics.where((element) => element.id == topic.id),
      isNotEmpty,
    );

    expect(
      (await repository.removeQuestion(topic.questions.single.id)).isSuccess,
      isTrue,
    );
    expect(notifications, 2);

    expect(
      (await repository.editTopic(
        topic.id,
        'Renamed',
        'New description',
      )).isSuccess,
      isTrue,
    );
    expect(notifications, 3);

    final renamed = repository.topics.where((t) => t.id == topic.id).single;
    expect(renamed.title, 'Renamed');
    expect(renamed.questions, isEmpty);
  });

  test('a failed mutation keeps the snapshot and does not notify', () async {
    final repository = CatalogRepositoryImpl(
      userTopicsRepository: _FailingUserTopics(),
    );
    addTearDown(repository.dispose);
    expect((await repository.loadSnapshot()).isSuccess, isTrue);

    var notifications = 0;
    final subscription = repository.updates.listen((_) => notifications++);
    addTearDown(subscription.cancel);
    final before = repository.topics.length;

    // The storage write failure surfaces as an unexpected programming error
    // (Error, not Exception) and never changes the published snapshot or
    // fires an update.
    await expectLater(
      repository.createTopic('Docker', '', []),
      throwsStateError,
    );
    expect(repository.topics.length, before);
    expect(notifications, 0);
    expect(repository.initialization, CatalogInitialization.loaded);
  });
}
