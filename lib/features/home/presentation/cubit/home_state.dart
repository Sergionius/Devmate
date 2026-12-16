import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../training/domain/entities/training_progress.dart';

part 'home_state.freezed.dart';

@freezed
abstract class HomeState with _$HomeState {
  const factory HomeState({
    @Default(<InterviewTopic>[]) List<InterviewTopic> topics,
    @Default(TrainingProgress.empty) TrainingProgress progress,
    @Default(true) bool progressLoading,
    @Default(false) bool progressLoadFailed,
    @Default(false) bool creatingTopic,
    @Default(false) bool topicCreationFailed,
  }) = _HomeState;
}
