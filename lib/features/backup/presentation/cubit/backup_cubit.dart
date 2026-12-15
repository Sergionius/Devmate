import 'package:bloc/bloc.dart';

import '../../domain/entities/backup_document.dart';
import '../../domain/repositories/backup_repository.dart';
import 'backup_state.dart';

class BackupCubit extends Cubit<BackupState> {
  BackupCubit(this._repository) : super(const BackupState());

  final BackupRepository _repository;

  String exportQuestions() => _repository.exportQuestions();
  BackupDocument parseBackup(String source) => _repository.parseBackup(source);

  Future<T> run<T>(Future<T> Function() action) async {
    if (state.working) throw StateError('A data operation is already running');
    emit(state.copyWith(working: true));
    try {
      return await action();
    } finally {
      if (!isClosed) emit(state.copyWith(working: false));
    }
  }

  Future<void> importQuestions(String source, {required bool replace}) =>
      run(() => _repository.importQuestions(source, replace: replace));

  Future<String> createBackup({
    required bool includeChats,
    required DateTime now,
  }) => _repository.createBackup(includeChats: includeChats, now: now);

  Future<void> restoreBackup(BackupDocument document, {required bool merge}) =>
      run(() => _repository.restoreBackup(document, merge: merge));

  Future<void> resetProgress() => run(_repository.resetProgress);
  Future<void> resetAll() => run(_repository.resetAll);
}
