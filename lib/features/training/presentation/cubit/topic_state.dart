import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../catalog/domain/entities/interview_topic.dart';
import '../../domain/entities/training_progress.dart';

part 'topic_state.freezed.dart';

@freezed
abstract class TopicState with _$TopicState {
  const factory TopicState({
    InterviewTopic? topic,
    @Default(TrainingProgress.empty) TrainingProgress progress,
    @Default(false) bool resettingProgress,
    @Default(false) bool resetFailed,
  }) = _TopicState;
}
