import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../domain/entities/training_progress.dart';
import '../../domain/repositories/progress_repository.dart';
import 'topic_state.dart';

@injectable
class TopicCubit extends Cubit<TopicState> {
  TopicCubit(
    this._catalog,
    this._progress,
    this._progressResetter,
    @factoryParam this.topicId,
  ) : super(
        TopicState(
          topic: _catalog.topicById(topicId),
          progress: _progress.progress,
        ),
      ) {
    _catalogSubscription = _catalog.updates.listen((_) => _syncTopic());
    _progressSubscription = _progress.updates.listen(_syncProgress);
    _syncTopic();
    _syncProgress(_progress.progress);
  }

  final CatalogReader _catalog;
  final ProgressReader _progress;
  final ProgressResetter _progressResetter;
  final String topicId;
  StreamSubscription<void>? _catalogSubscription;
  StreamSubscription<TrainingProgress>? _progressSubscription;

  void _syncTopic() {
    if (isClosed) return;
    emit(state.copyWith(topic: _catalog.topicById(topicId)));
  }

  void _syncProgress(TrainingProgress progress) {
    if (isClosed) return;
    emit(state.copyWith(progress: progress, resetFailed: false));
  }

  Future<Result<void>> resetTopicProgress() async {
    if (isClosed) return const Result.failure(CancellationFailure());
    if (state.resettingProgress) {
      return const Result.failure(CancellationFailure());
    }
    final topic = _catalog.topicById(topicId);
    if (topic == null) {
      emit(state.copyWith(topic: null, resetFailed: true));
      return const Result.failure(ValidationFailure.malformed());
    }

    emit(state.copyWith(resettingProgress: true, resetFailed: false));
    try {
      final result = await _progressResetter.resetTopicProgress(topic);
      if (!isClosed) {
        emit(
          state.copyWith(
            resettingProgress: false,
            resetFailed: result.isFailure,
          ),
        );
      }
      return result;
    } on Exception {
      if (!isClosed) {
        emit(state.copyWith(resettingProgress: false, resetFailed: true));
      }
      return const Result.failure(StorageFailure.write());
    } finally {
      if (!isClosed && state.resettingProgress) {
        emit(state.copyWith(resettingProgress: false));
      }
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
