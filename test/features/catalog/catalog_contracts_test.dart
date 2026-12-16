import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_editor.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_reader.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_transfer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CatalogRepositoryImpl repository;

  setUp(() {
    repository = CatalogRepositoryImpl(baseTopics: const []);
  });

  tearDown(() async => repository.dispose());

  test('narrow contracts are implemented by one immutable source', () {
    expect(repository, isA<CatalogReader>());
    expect(repository, isA<CatalogEditor>());
    expect(repository, isA<CatalogTransfer>());
    expect(repository.snapshot.topics, isEmpty);
    expect(repository.snapshot.topics.clear, throwsUnsupportedError);
  });

  test('in-memory repositories are initialized from construction', () async {
    // Intentionally in-memory repositories (no datasource) have no storage
    // to read: mutations and exports work immediately.
    expect(repository.initialization, CatalogInitialization.loaded);
    final created = await repository.createTopic('Immediate', '', []);
    expect(created.isSuccess, isTrue);
    expect(repository.exportSnapshot().topics.single.title, 'Immediate');
  });

  test(
    'typed edit operations return validation failures without mutation',
    () async {
      final result = await repository.appendQuestions('missing', [('Q?', 'A')]);

      expect(result.isFailure, isTrue);
      expect(repository.snapshot.topics, isEmpty);
    },
  );

  test(
    'typed transfer uses fresh import IDs and preserves restore IDs',
    () async {
      final imported = await repository.createTopic('Topic', '', [('Q?', 'A')]);
      final original = imported.valueOrNull!;

      final transferSnapshot = repository.exportSnapshot();
      expect(transferSnapshot.topics.single.id, original.id);

      final restored = await repository.restoreSnapshot(transferSnapshot);
      expect(restored.isSuccess, isTrue);
      expect(repository.snapshot.topics.single.id, original.id);
      expect(
        repository.snapshot.topics.single.questions.single.id,
        original.questions.single.id,
      );
    },
  );
}
