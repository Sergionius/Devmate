import 'package:bloc/bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/chat_summary.dart';
import '../../domain/repositories/chat_history_access.dart';
import 'chat_history_state.dart';

@injectable
class ChatHistoryCubit extends Cubit<ChatHistoryState> {
  ChatHistoryCubit(this._repository) : super(const ChatHistoryState());

  final ChatHistoryAccess _repository;
  int _loadVersion = 0;

  /// Reloads the conversation list.
  ///
  /// A failed read is reported through `state.readError`; unexpected
  /// programming errors propagate. Overlapping loads keep the freshest
  /// result via a generation counter.
  Future<void> load() async {
    final version = ++_loadVersion;
    emit(
      state.copyWith(
        loading: state.chats.isEmpty,
        readError: false,
        writeError: false,
      ),
    );
    final result = await _repository.list();
    if (!isClosed && version == _loadVersion) {
      switch (result) {
        case Success<List<ChatSummary>>(:final value):
          emit(state.copyWith(loading: false, chats: List.unmodifiable(value)));
        case Failure<List<ChatSummary>>():
          emit(state.copyWith(loading: false, readError: true));
      }
    }
  }

  /// Creates a conversation.
  ///
  /// A failed creation returns a typed [Failure] and never a successful
  /// absent value; only the UI's empty-conversation flow decides to
  /// intentionally drop an empty conversation. An overlapping creation is
  /// rejected with a [CancellationFailure]. The `busy` flag stays set after
  /// a successful creation until [finishCreation] completes the flow.
  Future<Result<ChatSummary>> create() async {
    if (state.busy) {
      return const Result.failure(
        CancellationFailure(message: 'chat creation already in progress'),
      );
    }
    emit(state.copyWith(busy: true, writeError: false));
    final result = await _repository.create();
    if (result case Failure<ChatSummary>(:final failure)) {
      if (!isClosed) {
        emit(state.copyWith(busy: false, readError: false, writeError: true));
      }
      return Result.failure(failure);
    }
    return Result.success((result as Success<ChatSummary>).value);
  }

  /// Deletes [id] when it has no messages.
  ///
  /// `Success(true)` reports a deleted empty conversation, `Success(false)`
  /// reports a conversation intentionally kept because it has messages, and
  /// a [Failure] reports a failed presence check or deletion through
  /// `state.writeError` as well.
  Future<Result<bool>> removeIfEmpty(String id) async {
    if (!isClosed) emit(state.copyWith(writeError: false));
    final presence = await _repository.hasMessages(id);
    if (presence case Failure<bool>(:final failure)) {
      if (!isClosed) emit(state.copyWith(writeError: true));
      return Result.failure(failure);
    }
    if ((presence as Success<bool>).value) {
      return const Result.success(false);
    }

    final deletion = await _repository.delete(id);
    if (deletion case Failure<void>(:final failure)) {
      if (!isClosed) emit(state.copyWith(writeError: true));
      return Result.failure(failure);
    }
    return const Result.success(true);
  }

  void finishCreation() {
    if (!isClosed) emit(state.copyWith(busy: false));
  }

  /// Deletes a conversation and reloads the list.
  ///
  /// A failed deletion is reported through `state.writeError`; unexpected
  /// programming errors propagate.
  Future<void> delete(String id) async {
    if (!isClosed) emit(state.copyWith(writeError: false));
    final result = await _repository.delete(id);
    if (result is Failure<void>) {
      if (!isClosed) emit(state.copyWith(writeError: true));
      return;
    }
    if (!isClosed) await load();
  }
}
