import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';

/// Pure catalog search: finds topics and questions matching every term of
/// [query], case-insensitively, keeping the navigable question indexes.
class QuestionSearchHit {
  const QuestionSearchHit(this.topic, this.question, this.index, this.inAnswer);

  final InterviewTopic topic;
  final InterviewQuestion question;
  final int index;
  final bool inAnswer;
}

class CatalogSearchResults {
  factory CatalogSearchResults(
    Iterable<InterviewTopic> topics,
    Iterable<QuestionSearchHit> questions,
  ) => CatalogSearchResults._(
    List.unmodifiable(topics),
    List.unmodifiable(questions),
  );

  const CatalogSearchResults._(this.topics, this.questions);

  static const empty = CatalogSearchResults._([], []);

  final List<InterviewTopic> topics;
  final List<QuestionSearchHit> questions;
}

CatalogSearchResults searchCatalog(
  Iterable<InterviewTopic> catalog,
  String query, {
  bool includeAnswers = false,
}) {
  final terms = query.trim().toLowerCase().split(RegExp(r'\s+'));
  if (terms.length == 1 && terms.single.isEmpty) {
    return CatalogSearchResults.empty;
  }

  bool matches(String value) {
    final text = value.toLowerCase();
    return terms.every(text.contains);
  }

  final topics = <InterviewTopic>[];
  final questions = <QuestionSearchHit>[];
  for (final topic in catalog) {
    if (matches(topic.title) || matches(topic.description)) topics.add(topic);
    for (var index = 0; index < topic.questions.length; index++) {
      final question = topic.questions[index];
      final inPrompt = matches(question.prompt);
      final inAnswer = includeAnswers && matches(question.answer);
      if (inPrompt || inAnswer) {
        questions.add(
          QuestionSearchHit(topic, question, index, !inPrompt && inAnswer),
        );
      }
    }
  }
  return CatalogSearchResults(topics, questions);
}
