import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../chat/domain/entities/topic_draft.dart';

part 'vacancy_state.freezed.dart';

enum VacancyPhase { idle, generating, preview, saving }

enum VacancyFailure {
  notConfigured,
  generation,
  invalidReply,
  save,
  invalidDraft,
  missingTopic,
}

@freezed
abstract class VacancyState with _$VacancyState {
  const factory VacancyState({
    @Default(VacancyPhase.idle) VacancyPhase phase,
    @Default(<(String prompt, String answer)>[])
    List<(String prompt, String answer)> questions,
    @Default(<InterviewTopic>[]) List<InterviewTopic> topics,
    @Default('') String selectedTopicId,
    TopicDraft? draft,
    VacancyFailure? error,
  }) = _VacancyState;
}
