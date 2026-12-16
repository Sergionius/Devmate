import '../../../../core/result/result.dart';
import '../entities/interview_topic.dart';

/// Catalog mutations exposed to features that own editing workflows.
abstract interface class CatalogEditor {
  Future<Result<InterviewTopic>> createTopic(
    String title,
    String description,
    List<(String prompt, String answer)> questions,
  );
  Future<Result<void>> appendQuestions(
    String topicId,
    List<(String prompt, String answer)> questions,
  );
  Future<Result<void>> editQuestion(
    String questionId,
    String prompt,
    String answer,
  );
  Future<Result<void>> removeQuestion(String questionId);
  Future<Result<void>> editTopic(
    String topicId,
    String title,
    String description,
  );
}
