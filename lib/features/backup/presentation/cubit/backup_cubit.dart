import 'package:bloc/bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/backup_document.dart';
import '../../domain/entities/backup_failure.dart';
import '../../domain/repositories/backup_file_transfer.dart';
import '../../domain/repositories/backup_repository.dart';
import 'backup_state.dart';

@injectable
class BackupCubit extends Cubit<BackupState> {
  BackupCubit(this._repository, this._fileTransfer)
    : super(const BackupState());

  final BackupRepository _repository;
  final BackupFileTransfer _fileTransfer;

  Future<String?> pickJsonFile() => _fileTransfer.pickJsonFile();

  Future<void> shareJsonFile(String fileName, String content) =>
      _fileTransfer.shareJsonFile(fileName, content);

  bool get isWorking => state.operation != BackupOperation.idle;

  Result<String> exportQuestions() => _repository.exportQuestions();
  Result<BackupDocument> parseBackup(String source) =>
      _repository.parseBackup(source);

  Future<Result<void>> importQuestions(
    String source, {
    required bool replace,
  }) => _run(
    BackupOperation.importingQuestions,
    () => _repository.importQuestions(source, replace: replace),
  );

  Future<Result<String>> createBackup({
    required bool includeChats,
    required DateTime now,
  }) => _run(
    BackupOperation.creatingBackup,
    () => _repository.createBackup(includeChats: includeChats, now: now),
  );

  Future<Result<void>> restoreBackup(
    BackupDocument document, {
    required bool merge,
  }) => _run(
    BackupOperation.restoringBackup,
    () => _repository.restoreBackup(document, merge: merge),
  );

  Future<Result<void>> resetProgress() =>
      _run(BackupOperation.resettingProgress, _repository.resetProgress);

  Future<Result<void>> resetAll() =>
      _run(BackupOperation.resettingAll, _repository.resetAll);

  Future<Result<T>> _run<T>(
    BackupOperation operation,
    Future<Result<T>> Function() action,
  ) async {
    if (isWorking) {
      return const Result.failure(BackupFailure.operationFailed());
    }
    emit(state.copyWith(operation: operation));
    try {
      final result = await action();
      if (!isClosed) {
        emit(state.copyWith(operation: BackupOperation.idle));
      }
      return result;
    } on Exception {
      const failure = BackupFailure.operationFailed();
      if (!isClosed) {
        emit(state.copyWith(operation: BackupOperation.idle));
      }
      return const Result.failure(failure);
    } finally {
      if (!isClosed && state.operation != BackupOperation.idle) {
        emit(state.copyWith(operation: BackupOperation.idle));
      }
    }
  }
}
