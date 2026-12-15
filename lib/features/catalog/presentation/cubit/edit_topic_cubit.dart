import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../domain/repositories/catalog_editor.dart';
import '../../domain/repositories/catalog_reader.dart';
import 'edit_topic_state.dart';

@injectable
class EditTopicCubit extends Cubit<EditTopicState> {
  EditTopicCubit(this._reader, this._editor, @factoryParam this.topicId)
    : super(_initialState(_reader, topicId)) {
    _subscription = _reader.updates.listen(_syncTopic);
    // Re-read after subscribing so a broadcast update in the constructor gap
    // cannot leave this route scoped to a stale snapshot.
    _syncTopic();
  }

  final CatalogReader _reader;
  final CatalogEditor _editor;
  final String topicId;
  StreamSubscription<void>? _subscription;

  static EditTopicState _initialState(CatalogReader reader, String topicId) {
    final topic = reader.topicById(topicId);
    return EditTopicState(
      topic: topic,
      issue: topic == null ? EditTopicIssue.missingTopic : null,
    );
  }

  void _syncTopic([Object? _]) {
    if (isClosed) return;
    final topic = _reader.topicById(topicId);
    emit(
      state.copyWith(
        topic: topic,
        issue: topic == null
            ? EditTopicIssue.missingTopic
            : state.issue == EditTopicIssue.missingTopic
            ? null
            : state.issue,
      ),
    );
  }

  Future<Result<void>> saveMetadata(String title, String description) {
    final cleanTitle = title.trim();
    final currentTopic = _reader.topicById(topicId);
    if (currentTopic == null) {
      return _reject(
        EditTopicIssue.missingTopic,
        const ValidationFailure.malformed(),
      );
    }
    if (cleanTitle.isEmpty) {
      return _reject(
        EditTopicIssue.validation,
        const ValidationFailure.malformed(),
      );
    }
    final duplicate =
        _reader.hasTitle(cleanTitle) &&
        currentTopic.title.toLowerCase() != cleanTitle.toLowerCase();
    if (duplicate) {
      return _reject(
        EditTopicIssue.duplicateTitle,
        const ValidationFailure.malformed(),
      );
    }
    return _run(
      EditTopicOperation.metadata,
      () => _editor.editTopic(topicId, cleanTitle, description.trim()),
    );
  }

  Future<Result<void>> addQuestion(String prompt, String answer) {
    if (_questionIsInvalid(prompt, answer)) {
      return _reject(
        EditTopicIssue.validation,
        const ValidationFailure.malformed(),
      );
    }
    return _run(
      EditTopicOperation.addQuestion,
      () => _editor.appendQuestions(topicId, [(prompt.trim(), answer.trim())]),
    );
  }

  Future<Result<void>> editQuestion(
    String questionId,
    String prompt,
    String answer,
  ) {
    if (_questionIsInvalid(prompt, answer)) {
      return _reject(
        EditTopicIssue.validation,
        const ValidationFailure.malformed(),
      );
    }
    return _run(
      EditTopicOperation.editQuestion,
      () => _editor.editQuestion(questionId, prompt.trim(), answer.trim()),
    );
  }

  Future<Result<void>> deleteQuestion(String questionId) => _run(
    EditTopicOperation.deleteQuestion,
    () => _editor.removeQuestion(questionId),
  );

  bool _questionIsInvalid(String prompt, String answer) =>
      prompt.trim().isEmpty || answer.trim().isEmpty;

  Future<Result<void>> _reject(EditTopicIssue issue, AppFailure failure) async {
    if (!isClosed) emit(state.copyWith(issue: issue));
    return Result.failure(failure);
  }

  Future<Result<void>> _run(
    EditTopicOperation operation,
    Future<Result<void>> Function() action,
  ) async {
    if (isClosed) {
      return const Result.failure(CancellationFailure());
    }
    if (state.activeOperation != null) {
      emit(state.copyWith(issue: EditTopicIssue.duplicateOperation));
      return const Result.failure(CancellationFailure());
    }
    if (_reader.topicById(topicId) == null) {
      emit(state.copyWith(topic: null, issue: EditTopicIssue.missingTopic));
      return const Result.failure(ValidationFailure.malformed());
    }

    emit(state.copyWith(activeOperation: operation, issue: null));
    try {
      final result = await action();
      if (!isClosed) {
        final currentTopic = _reader.topicById(topicId);
        final failure = result.failureOrNull;
        emit(
          state.copyWith(
            topic: currentTopic,
            activeOperation: null,
            issue: currentTopic == null
                ? EditTopicIssue.missingTopic
                : failure == null
                ? null
                : failure.code == AppFailureCode.validation
                ? EditTopicIssue.validation
                : EditTopicIssue.persistence,
          ),
        );
      }
      return result;
    } on Exception {
      if (!isClosed) {
        emit(
          state.copyWith(
            activeOperation: null,
            issue: EditTopicIssue.persistence,
          ),
        );
      }
      return const Result.failure(StorageFailure.write());
    } finally {
      if (!isClosed && state.activeOperation != null) {
        emit(state.copyWith(activeOperation: null));
      }
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    await super.close();
  }
}
