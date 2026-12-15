import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/errors/app_failure.dart';

import '../../../chat_history/domain/entities/chat_message.dart';
import '../../domain/entities/topic_draft.dart';

part 'chat_state.freezed.dart';

enum ChatPhase { loading, ready, error }

enum ChatSaveOutcome { contentAdded, answerReplaced, saveFailed }

/// No API credentials are stored in state or emitted to observers.
@Freezed(toStringOverride: false)
abstract class ChatState with _$ChatState {
  const factory ChatState({
    @Default(ChatPhase.loading) ChatPhase phase,
    @Default(false) bool configured,
    @Default(false) bool historyLoadFailed,
    @Default(false) bool persistenceError,
    @Default(false) bool streaming,
    @Default(false) bool draftSaving,
    @Default(<ChatMessage>[]) List<ChatMessage> messages,
    AppFailure? failure,
    TopicDraft? draft,
    AnswerUpdate? answerUpdate,
  }) = _ChatState;
}
