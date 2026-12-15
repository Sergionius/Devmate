import 'catalog_snapshot.dart';

/// A validated, ID-free catalog payload intended for import or merge.
class CatalogImport {
  CatalogImport(Iterable<CatalogImportTopic> topics)
    : topics = List.unmodifiable(topics);

  factory CatalogImport.fromSnapshot(CatalogSnapshot snapshot) =>
      CatalogImport([
        for (final topic in snapshot.topics)
          CatalogImportTopic(
            title: topic.title,
            description: topic.description,
            questions: [
              for (final question in topic.questions)
                (question.prompt, question.answer),
            ],
          ),
      ]);

  final List<CatalogImportTopic> topics;
}

class CatalogImportTopic {
  CatalogImportTopic({
    required this.title,
    required this.description,
    required Iterable<(String prompt, String answer)> questions,
  }) : questions = List.unmodifiable(questions);

  final String title;
  final String description;
  final List<(String prompt, String answer)> questions;
}
