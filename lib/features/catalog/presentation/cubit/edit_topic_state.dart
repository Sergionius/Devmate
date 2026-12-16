import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/interview_topic.dart';

part 'edit_topic_state.freezed.dart';

enum EditTopicOperation { metadata, addQuestion, editQuestion, deleteQuestion }

enum EditTopicIssue {
  duplicateOperation,
  duplicateTitle,
  validation,
  missingTopic,
  persistence,
}

@freezed
abstract class EditTopicState with _$EditTopicState {
  const factory EditTopicState({
    InterviewTopic? topic,
    EditTopicOperation? activeOperation,
    EditTopicIssue? issue,
  }) = _EditTopicState;

  const EditTopicState._();

  bool get isBusy => activeOperation != null;
}
