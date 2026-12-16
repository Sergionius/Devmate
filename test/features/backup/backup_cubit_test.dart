import 'dart:async';

import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/backup/domain/entities/backup_document.dart';
import 'package:devmate/features/backup/domain/entities/backup_failure.dart';
import 'package:devmate/features/backup/domain/repositories/backup_file_transfer.dart';
import 'package:devmate/features/backup/domain/repositories/backup_repository.dart';
import 'package:devmate/features/backup/presentation/cubit/backup_cubit.dart';
import 'package:devmate/features/backup/presentation/cubit/backup_state.dart';
import 'package:flutter_test/flutter_test.dart';

class _BackupFileTransfer implements BackupFileTransfer {
  @override
  Future<String?> pickJsonFile() async => null;

  @override
  Future<void> shareJsonFile(String fileName, String content) async {}
}

void main() {
  late _BackupRepository repository;
  late BackupCubit cubit;

  setUp(() {
    repository = _BackupRepository();
    cubit = BackupCubit(repository, _BackupFileTransfer());
  });

  tearDown(() async => cubit.close());

  test('exposes operation state and rejects overlapping operations', () async {
    final pending = Completer<Result<String>>();
    repository.createBackupResult = pending.future;

    final creating = cubit.createBackup(
      includeChats: false,
      now: DateTime.utc(2025),
    );
    expect(cubit.state.operation, BackupOperation.creatingBackup);
    expect(cubit.isWorking, isTrue);

    final rejected = await cubit.resetAll();
    expect(rejected.failureOrNull, isA<BackupFailure>());
    expect(repository.resetAllCalls, 0);

    pending.complete(const Result.success('backup'));
    expect((await creating).valueOrNull, 'backup');
    expect(cubit.state.operation, BackupOperation.idle);
  });

  test(
    'propagates unexpected errors and always clears operation state',
    () async {
      repository.createBackupResult = Future.error(
        StateError('programming error'),
      );

      await expectLater(
        cubit.createBackup(includeChats: false, now: DateTime.utc(2025)),
        throwsStateError,
      );
      expect(cubit.state.operation, BackupOperation.idle);
    },
  );

  test(
    'publishes typed operation failure and returns it to the caller',
    () async {
      const failure = BackupFailure.invalidDocument();
      repository.resetAllResult = const Result.failure(failure);

      final result = await cubit.resetAll();

      expect(result.failureOrNull, failure);
      expect(cubit.state.operation, BackupOperation.idle);
    },
  );
}

class _BackupRepository implements BackupRepository {
  Future<Result<String>> createBackupResult = Future.value(
    const Result.success('backup'),
  );
  Result<void> resetAllResult = Result.voidSuccess();
  int resetAllCalls = 0;

  @override
  Result<String> exportQuestions() => const Result.success('questions');

  @override
  Future<Result<void>> importQuestions(
    String source, {
    required bool replace,
  }) async => Result.voidSuccess();

  @override
  Future<Result<String>> createBackup({
    required bool includeChats,
    required DateTime now,
  }) => createBackupResult;

  @override
  Result<BackupDocument> parseBackup(String source) =>
      const Result.failure(BackupFailure.invalidDocument());

  @override
  Future<Result<void>> restoreBackup(
    BackupDocument document, {
    required bool merge,
  }) async => Result.voidSuccess();

  @override
  Future<Result<void>> resetProgress() async => Result.voidSuccess();

  @override
  Future<Result<void>> resetAll() async {
    resetAllCalls++;
    return resetAllResult;
  }
}
