import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/chat_summary.dart';

part 'chat_history_state.freezed.dart';

@freezed
abstract class ChatHistoryState with _$ChatHistoryState {
  const factory ChatHistoryState({
    @Default(true) bool loading,
    @Default(false) bool busy,
    @Default(false) bool readError,
    @Default(false) bool writeError,
    @Default(<ChatSummary>[]) List<ChatSummary> chats,
  }) = _ChatHistoryState;
}
