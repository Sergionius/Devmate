import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/interview_topic.dart';

part 'catalog_state.freezed.dart';

/// Display state of the composed catalog snapshot.
///
/// [topics] mirrors the catalog repository snapshot: built-in topics, user
/// topics, extra questions and overrides are already merged. The state is
/// replaced wholesale after every applied catalog change; it carries no
/// persistence or loading flags because the composition root loads the
/// catalog before the first frame, and mutations report failures through
/// their own futures.
@freezed
abstract class CatalogState with _$CatalogState {
  const factory CatalogState({
    @Default(<InterviewTopic>[]) List<InterviewTopic> topics,
  }) = _CatalogState;
}
