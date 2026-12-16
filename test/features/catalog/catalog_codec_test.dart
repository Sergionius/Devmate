import 'package:devmate/features/catalog/data/repositories/catalog_codec_impl.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = CatalogCodecImpl();

  test('snapshot roundtrip preserves identifiers and allows empty catalog', () {
    final source =
        '{"version":1,"topics":[{"id":"topic-a","title":"A","description":"","questions":[{"id":"q-a","prompt":"Question","answer":"Answer"}]}]}';
    final snapshot = codec.decodeSnapshot(
      codec.encodeSnapshot(codec.decodeSnapshot(source)),
    );

    expect(snapshot.topics.single.id, 'topic-a');
    expect(snapshot.topics.single.questions.single.id, 'q-a');
    expect(codec.decodeSnapshot('{"version":1,"topics":[]}').topics, isEmpty);
  });

  test('import conversion is typed and omits source identifiers', () {
    final imported = codec.decodeImport(
      '{"version":1,"topics":[{"id":"source-id","title":"A","description":"","questions":[{"id":"source-question","prompt":"Question","answer":"Answer"}]}]}',
    );
    expect(imported.topics.single.title, 'A');
    expect(imported.topics.single.questions.single, ('Question', 'Answer'));
  });

  test('restore validation rejects duplicate IDs', () {
    const source =
        '{"version":1,"topics":[{"id":"t","title":"A","description":"","questions":[{"id":"q","prompt":"Q","answer":"A"}]},{"id":"t","title":"B","description":"","questions":[]}]}';
    expect(() => codec.decodeSnapshot(source), throwsFormatException);
  });
}
