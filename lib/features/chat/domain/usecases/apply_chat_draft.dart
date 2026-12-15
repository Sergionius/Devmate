import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../catalog/domain/repositories/catalog_editor.dart';
import '../entities/chat_context.dart';
import '../entities/topic_draft.dart';

/// Applies user-confirmed catalog proposals through the narrow editor contract.
class ApplyChatDraft {
  const ApplyChatDraft(this.catalogEditor);

  final CatalogEditor? catalogEditor;

  Future<Result<void>> applyTopicDraft(
    ChatContext context,
    TopicDraft draft,
  ) async {
    final editor = catalogEditor;
    if (editor == null) {
      return const Result.failure(ValidationFailure.malformed());
    }
    try {
      final extensionTopicId = context.extensionTopicId;
      if (extensionTopicId != null) {
        return await editor.appendQuestions(extensionTopicId, draft.questions);
      }
      if (context is FreeConversationContext ||
          context is TopicDiscussionContext ||
          context is NewTopicCreationContext) {
        final title = draft.title?.trim();
        if (title == null || title.isEmpty) {
          return const Result.failure(ValidationFailure.malformed());
        }
        return await editor.createTopic(
          title,
          draft.description ?? '',
          draft.questions,
        );
      }
      return const Result.failure(ValidationFailure.malformed());
    } on Exception {
      return const Result.failure(StorageFailure.write());
    }
  }

  Future<Result<void>> replaceAnswer(
    ChatContext context,
    AnswerUpdate update,
  ) async {
    final questionId = context.editableQuestionId;
    final editor = catalogEditor;
    if (questionId == null || editor == null) {
      return const Result.failure(ValidationFailure.malformed());
    }
    try {
      return await editor.editQuestion(
        questionId,
        update.prompt,
        update.answer,
      );
    } on Exception {
      return const Result.failure(StorageFailure.write());
    }
  }
}
