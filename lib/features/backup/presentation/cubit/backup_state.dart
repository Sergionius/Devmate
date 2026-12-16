import 'package:freezed_annotation/freezed_annotation.dart';

part 'backup_state.freezed.dart';

enum BackupOperation {
  idle,
  importingQuestions,
  creatingBackup,
  restoringBackup,
  resettingProgress,
  resettingAll,
}

@freezed
abstract class BackupState with _$BackupState {
  const factory BackupState({
    @Default(BackupOperation.idle) BackupOperation operation,
  }) = _BackupState;
}
