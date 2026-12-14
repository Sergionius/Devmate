import '../../domain/entities/interview_question.dart';
import '../../domain/entities/interview_topic.dart';

/// Storage DTOs for user topics and user questions.
///
/// Their JSON shape is part of the persisted contract with previous
/// application versions (`id`, `title`, `description`, `questions` with
/// `id`/`prompt`/`answer`) and must not change. Parsing is lenient by
/// design: a broken entry is skipped instead of failing the whole load,
/// matching the historical behavior. These are plain validating DTOs
/// rather than Freezed classes because the storage contract tolerates
/// partial documents and skips invalid entries silently.
class UserQuestionDto {
  const UserQuestionDto({
    required this.id,
    required this.prompt,
    required this.answer,
  });

  final String id;
  final String prompt;
  final String answer;

  /// `null` when the map is not a valid user question document.
  static UserQuestionDto? tryParse(Map<String, dynamic> json) {
    final id = json['id'];
    final prompt = json['prompt'];
    final answer = json['answer'];
    if (id is! String || prompt is! String || answer is! String) return null;
    return UserQuestionDto(id: id, prompt: prompt, answer: answer);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'prompt': prompt,
    'answer': answer,
  };
}

class UserTopicDto {
  const UserTopicDto({
    required this.id,
    required this.title,
    required this.description,
    required this.questions,
  });

  final String id;
  final String title;
  final String description;
  final List<UserQuestionDto> questions;

  /// `null` when the map is not a valid user topic document; invalid
  /// questions inside an otherwise valid topic are skipped.
  static UserTopicDto? tryParse(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    final questions = json['questions'];
    if (id is! String || title is! String || questions is! List) return null;
    final parsed = questions
        .map((question) {
          if (question is! Map<String, dynamic>) return null;
          return UserQuestionDto.tryParse(question);
        })
        .whereType<UserQuestionDto>()
        .toList();
    return UserTopicDto(
      id: id,
      title: title,
      description: json['description'] is String
          ? json['description'] as String
          : '',
      questions: parsed,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'questions': [for (final question in questions) question.toJson()],
  };
}

/// Data-layer mapping between user data DTOs and catalog entities.
extension UserQuestionDtoX on UserQuestionDto {
  InterviewQuestion toEntity() => InterviewQuestion(id, prompt, answer);
}

extension UserTopicDtoX on UserTopicDto {
  InterviewTopic toEntity() => InterviewTopic(id, title, description, [
    for (final question in questions) question.toEntity(),
  ]);
}

UserQuestionDto userQuestionToDto(InterviewQuestion question) =>
    UserQuestionDto(
      id: question.id,
      prompt: question.prompt,
      answer: question.answer,
    );

UserTopicDto userTopicToDto(InterviewTopic topic) => UserTopicDto(
  id: topic.id,
  title: topic.title,
  description: topic.description,
  questions: [
    for (final question in topic.questions) userQuestionToDto(question),
  ],
);
