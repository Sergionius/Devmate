import 'package:freezed_annotation/freezed_annotation.dart';

part 'backup_state.freezed.dart';

@freezed
abstract class BackupState with _$BackupState {
  const factory BackupState({@Default(false) bool working}) = _BackupState;
}
