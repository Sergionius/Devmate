import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../catalog/domain/repositories/catalog_editor.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../../training/domain/entities/training_progress.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import 'home_state.dart';

@injectable
class HomeCubit extends Cubit<HomeState> {
  HomeCubit(this._catalog, this._catalogEditor, this._progress)
    : super(
        HomeState(
          topics: List.unmodifiable(_catalog.topics),
          progress: _progress.progress,
        ),
      ) {
    _catalogSubscription = _catalog.updates.listen((_) => _syncCatalog());
    _progressSubscription = _progress.updates.listen(_syncProgress);
    _syncCatalog();
    _syncProgress(_progress.progress);
  }

  final CatalogReader _catalog;
  final CatalogEditor _catalogEditor;
  final ProgressReader _progress;
  StreamSubscription<void>? _catalogSubscription;
  StreamSubscription<TrainingProgress>? _progressSubscription;

  void _syncCatalog() {
    if (isClosed) return;
    emit(state.copyWith(topics: List.unmodifiable(_catalog.topics)));
  }

  void _syncProgress(TrainingProgress progress) {
    if (isClosed) return;
    emit(state.copyWith(progress: progress, progressLoadFailed: false));
  }

  /// Requests progress initialization through the idempotent
  /// [ProgressReader.ensureInitialized] contract: simultaneous requests
  /// (startup and this Cubit) share one in-flight storage read, a successful
  /// initialization is reused without rereading, and a failed attempt can be
  /// retried from the Home error state. This non-blocking Home retry path is
  /// independent of the application-level blocking startup error screen.
  Future<Result<void>> loadProgress() async {
    if (state.progressLoading == true && _loadingProgress) {
      return const Result.failure(CancellationFailure());
    }
    _loadingProgress = true;
    emit(state.copyWith(progressLoading: true, progressLoadFailed: false));
    try {
      final result = await _progress.ensureInitialized();
      if (!isClosed) {
        emit(
          state.copyWith(
            progress: _progress.progress,
            progressLoading: false,
            progressLoadFailed: result.isFailure,
          ),
        );
      }
      return result;
    } finally {
      _loadingProgress = false;
      if (!isClosed && state.progressLoading) {
        emit(state.copyWith(progressLoading: false, progressLoadFailed: true));
      }
    }
  }

  bool _loadingProgress = false;

  Future<Result<InterviewTopic>> createTopic(
    String title,
    String description,
  ) async {
    if (state.creatingTopic) {
      return const Result.failure(CancellationFailure());
    }
    emit(state.copyWith(creatingTopic: true, topicCreationFailed: false));
    try {
      final result = await _catalogEditor.createTopic(
        title.trim(),
        description.trim(),
        const [],
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            creatingTopic: false,
            topicCreationFailed: result.isFailure,
          ),
        );
      }
      return result;
    } on Exception {
      if (!isClosed) {
        emit(state.copyWith(creatingTopic: false, topicCreationFailed: true));
      }
      return const Result.failure(StorageFailure.write());
    }
  }

  @override
  Future<void> close() async {
    await _catalogSubscription?.cancel();
    await _progressSubscription?.cancel();
    _catalogSubscription = null;
    _progressSubscription = null;
    await super.close();
  }
}
