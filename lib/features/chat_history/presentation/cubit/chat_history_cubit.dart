import 'package:bloc/bloc.dart';

import '../../domain/entities/chat_summary.dart';
import '../../domain/repositories/chat_history_access.dart';
import 'chat_history_state.dart';

class ChatHistoryCubit extends Cubit<ChatHistoryState> {
  ChatHistoryCubit(this._repository) : super(const ChatHistoryState());

  final ChatHistoryAccess _repository;
  int _loadVersion = 0;

  Future<void> load() async {
    final version = ++_loadVersion;
    emit(state.copyWith(loading: state.chats.isEmpty, readError: false));
    try {
      final chats = await _repository.list();
      if (!isClosed && version == _loadVersion) {
        emit(state.copyWith(loading: false, chats: List.unmodifiable(chats)));
      }
    } catch (_) {
      if (!isClosed && version == _loadVersion) {
        emit(state.copyWith(loading: false, readError: true));
      }
    }
  }

  Future<ChatSummary?> create() async {
    if (state.busy) return null;
    emit(state.copyWith(busy: true));
    try {
      return await _repository.create();
    } catch (_) {
      if (!isClosed) emit(state.copyWith(busy: false));
      rethrow;
    }
  }

  Future<bool> removeIfEmpty(String id) async {
    final empty = !await _repository.hasMessages(id);
    if (empty) await _repository.delete(id);
    return empty;
  }

  void finishCreation() {
    if (!isClosed) emit(state.copyWith(busy: false));
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    if (!isClosed) await load();
  }
}
