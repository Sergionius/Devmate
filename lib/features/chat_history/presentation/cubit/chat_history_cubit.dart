import 'package:bloc/bloc.dart';
import 'package:injectable/injectable.dart';

import '../../domain/entities/chat_summary.dart';
import '../../domain/repositories/chat_history_access.dart';
import 'chat_history_state.dart';

@injectable
class ChatHistoryCubit extends Cubit<ChatHistoryState> {
  ChatHistoryCubit(this._repository) : super(const ChatHistoryState());

  final ChatHistoryAccess _repository;
  int _loadVersion = 0;

  Future<void> load() async {
    final version = ++_loadVersion;
    emit(
      state.copyWith(
        loading: state.chats.isEmpty,
        readError: false,
        writeError: false,
      ),
    );
    try {
      final result = await _repository.list();
      if (!isClosed && version == _loadVersion) {
        emit(
          state.copyWith(
            loading: false,
            readError: result.isFailure,
            chats: result.valueOrNull == null
                ? state.chats
                : List.unmodifiable(result.valueOrNull!),
          ),
        );
      }
    } catch (_) {
      if (!isClosed && version == _loadVersion) {
        emit(state.copyWith(loading: false, readError: true));
      }
    }
  }

  Future<ChatSummary?> create() async {
    if (state.busy) return null;
    emit(state.copyWith(busy: true, writeError: false));
    try {
      final result = await _repository.create();
      if (result.isFailure) {
        if (!isClosed) {
          emit(state.copyWith(busy: false, readError: false, writeError: true));
        }
        return null;
      }
      return result.valueOrNull;
    } catch (_) {
      if (!isClosed) emit(state.copyWith(busy: false, writeError: true));
      rethrow;
    }
  }

  Future<bool> removeIfEmpty(String id) async {
    if (!isClosed) emit(state.copyWith(writeError: false));
    final messages = await _repository.hasMessages(id);
    if (messages.isFailure) {
      if (!isClosed) emit(state.copyWith(writeError: true));
      return false;
    }
    final empty = messages.valueOrNull == false;
    if (!empty) return false;

    final deletion = await _repository.delete(id);
    if (deletion.isFailure) {
      if (!isClosed) emit(state.copyWith(writeError: true));
      return false;
    }
    return true;
  }

  void finishCreation() {
    if (!isClosed) emit(state.copyWith(busy: false));
  }

  Future<void> delete(String id) async {
    if (!isClosed) emit(state.copyWith(writeError: false));
    final result = await _repository.delete(id);
    if (result.isFailure) {
      if (!isClosed) emit(state.copyWith(writeError: true));
      return;
    }
    if (!isClosed) await load();
  }
}
