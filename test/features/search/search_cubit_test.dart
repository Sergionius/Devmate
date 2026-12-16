import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/search/presentation/cubit/search_cubit.dart';
import 'package:devmate/features/search/presentation/cubit/search_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CatalogRepositoryImpl catalog;
  late SearchCubit cubit;

  setUp(() {
    catalog = CatalogRepositoryImpl(baseTopics: const []);
    cubit = SearchCubit(catalog);
  });

  tearDown(() => cubit.close());

  test(
    'an empty query publishes empty results and is a no-op when unchanged',
    () {
      expect(cubit.state, const SearchState());
      expect(cubit.state.results.topics, isEmpty);
      expect(cubit.state.results.questions, isEmpty);
      final state = cubit.state;
      cubit.setQuery('');
      expect(identical(cubit.state, state), isTrue);
    },
  );

  test('typing a query filters topics by title and description', () async {
    final topic = (await catalog.createTopic(
      'Flutter layout',
      'Widgets and constraints',
      [],
    )).valueOrNull!;
    cubit.setQuery('flutter');
    expect(cubit.state.query, 'flutter');
    expect(cubit.state.results.topics.single.id, topic.id);
    expect(cubit.state.results.questions, isEmpty);

    cubit.setQuery('constraints');
    expect(cubit.state.results.topics.single.id, topic.id);
  });

  test('answer matching requires the separate filter', () async {
    expect(
      (await catalog.createTopic('Storage', 'Persistence', [
        ('What is a key?', 'A string identifying a value.'),
      ])).isSuccess,
      isTrue,
    );
    cubit.setQuery('identifying');
    expect(cubit.state.results.questions, isEmpty);

    cubit.setIncludeAnswers(true);
    final hit = cubit.state.results.questions.single;
    expect(hit.inAnswer, isTrue);
    expect(hit.index, 0);

    cubit.setIncludeAnswers(false);
    expect(cubit.state.results.questions, isEmpty);
  });

  test('results refresh when the shared catalog changes', () async {
    cubit.setQuery('history');
    expect(cubit.state.results.topics, isEmpty);
    final topic = (await catalog.createTopic(
      'History',
      'How it happened',
      [],
    )).valueOrNull!;
    expect(cubit.state.results.topics.single.id, topic.id);
  });

  test('unchanged inputs do not publish a new state', () async {
    expect(
      (await catalog.createTopic('Dart', 'Language', [])).isSuccess,
      isTrue,
    );
    cubit.setQuery('dart');
    final state = cubit.state;
    cubit.setQuery('dart');
    cubit.setIncludeAnswers(false);
    expect(identical(cubit.state, state), isTrue);
  });
}
