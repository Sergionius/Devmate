import 'dart:async';

import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_summary.dart';
import 'package:devmate/features/chat_history/domain/repositories/chat_history_access.dart';
import 'package:devmate/features/chat_history/presentation/cubit/chat_history_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _History implements ChatHistoryAccess {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  final pending = <Completer<Result<List<ChatSummary>>>>[];
  bool messages = false;
  bool deleted = false;
  bool failCreate = false;
  bool failDelete = false;
  Completer<void>? createGate;
  bool breakList = false;
  bool breakCreate = false;

  @override
  Future<Result<List<ChatSummary>>> list() {
    if (breakList) throw StateError('broken list');
    final completer = Completer<Result<List<ChatSummary>>>();
    pending.add(completer);
    return completer.future;
  }

  @override
  Future<Result<ChatSummary>> create() async {
    if (breakCreate) throw StateError('broken create');
    if (createGate case final gate?) await gate.future;
    if (failCreate) return const Result.failure(StorageFailure.write());
    return Result.success(
      ChatSummary(id: '1', title: '', updatedAt: DateTime.utc(2025)),
    );
  }

  @override
  Future<Result<void>> delete(String id) async {
    deleted = true;
    if (failDelete) return const Result.failure(StorageFailure.write());
    return Result.voidSuccess();
  }

  @override
  Future<Result<bool>> hasMessages(String id) async => Result.success(messages);
}

void main() {
  test('latest load wins even if an earlier read finishes later', () async {
    final repo = _History();
    final cubit = ChatHistoryCubit(repo);
    final first = cubit.load();
    final second = cubit.load();
    final newest = ChatSummary(
      id: 'new',
      title: 'New',
      updatedAt: DateTime.utc(2025),
    );
    repo.pending[1].complete(Result.success([newest]));
    await second;
    repo.pending[0].complete(const Result.success([]));
    await first;
    expect(cubit.state.chats.single.id, 'new');
    await cubit.close();
  });

  test('loaded chat summaries are copied into an immutable snapshot', () async {
    final repo = _History();
    final cubit = ChatHistoryCubit(repo);
    final loading = cubit.load();
    final chats = [
      ChatSummary(id: 'chat', title: 'Saved', updatedAt: DateTime.utc(2025)),
    ];
    repo.pending.single.complete(Result.success(chats));
    await loading;

    chats.clear();
    expect(cubit.state.chats, hasLength(1));
    expect(cubit.state.chats.clear, throwsUnsupportedError);
    await cubit.close();
  });

  test(
    'a failed read is reported as a read error, not an empty list',
    () async {
      final repo = _History();
      final cubit = ChatHistoryCubit(repo);
      final loading = cubit.load();
      repo.pending.single.complete(const Result.failure(StorageFailure.read()));
      await loading;

      expect(cubit.state.loading, isFalse);
      expect(cubit.state.readError, isTrue);
      expect(cubit.state.chats, isEmpty);
      await cubit.close();
    },
  );

  test('only deletes a newly created conversation when it is empty', () async {
    final repo = _History();
    final cubit = ChatHistoryCubit(repo);
    final created = await cubit.create();
    expect(created.isSuccess, isTrue);
    expect(created.valueOrNull?.id, '1');
    expect(cubit.state.busy, isTrue);
    repo.messages = true;
    final kept = await cubit.removeIfEmpty('1');
    expect(kept, const Result<bool>.success(false));
    expect(repo.deleted, isFalse);
    repo.messages = false;
    final removed = await cubit.removeIfEmpty('1');
    expect(removed, const Result<bool>.success(true));
    expect(repo.deleted, isTrue);
    cubit.finishCreation();
    expect(cubit.state.busy, isFalse);
    await cubit.close();
  });

  test('empty-chat deletion failure is reported and does not pop', () async {
    final repo = _History()..failDelete = true;
    final cubit = ChatHistoryCubit(repo);
    final removal = await cubit.removeIfEmpty('1');
    expect(removal.isFailure, isTrue);
    expect(removal.failureOrNull, isA<StorageFailure>());
    expect(repo.deleted, isTrue);
    expect(cubit.state.writeError, isTrue);
    await cubit.close();
  });

  test('delete write failure is exposed as a write error', () async {
    final repo = _History()..failDelete = true;
    final cubit = ChatHistoryCubit(repo);
    await cubit.delete('1');
    expect(cubit.state.writeError, isTrue);
    expect(cubit.state.readError, isFalse);
    repo.failDelete = false;
    expect((await cubit.removeIfEmpty('1')).isSuccess, isTrue);
    expect(cubit.state.writeError, isFalse);
    await cubit.close();
  });

  test('delete reloads history and reports a read failure', () async {
    final repo = _History();
    final cubit = ChatHistoryCubit(repo);
    final deletion = cubit.delete('1');
    await Future<void>.delayed(Duration.zero);
    expect(repo.deleted, isTrue);
    repo.pending.single.complete(const Result.failure(StorageFailure.read()));
    await deletion;
    expect(cubit.state.loading, isFalse);
    expect(cubit.state.readError, isTrue);
    await cubit.close();
  });

  test(
    'a failed creation is a typed failure that resets the busy flag',
    () async {
      final repo = _History()..failCreate = true;
      final cubit = ChatHistoryCubit(repo);
      final created = await cubit.create();
      expect(created, isA<Failure<ChatSummary>>());
      expect(created.failureOrNull?.code, AppFailureCode.storageWrite);
      expect(cubit.state.busy, isFalse);
      expect(cubit.state.writeError, isTrue);
      expect(cubit.state.readError, isFalse);
      repo.failCreate = false;
      final retry = await cubit.create();
      expect(retry, isA<Success<ChatSummary>>());
      expect(cubit.state.writeError, isFalse);
      await cubit.close();
    },
  );

  test('an overlapping creation is rejected as a typed cancellation', () async {
    final repo = _History()..createGate = Completer<void>();
    final cubit = ChatHistoryCubit(repo);
    final first = cubit.create();
    expect(cubit.state.busy, isTrue);
    final second = await cubit.create();
    expect(second.failureOrNull, isA<CancellationFailure>());
    expect(cubit.state.writeError, isFalse);
    repo.createGate!.complete();
    expect((await first).isSuccess, isTrue);
    expect(cubit.state.busy, isTrue);
    cubit.finishCreation();
    expect(cubit.state.busy, isFalse);
    await cubit.close();
  });

  test(
    'unexpected repository errors stay observable as thrown errors',
    () async {
      final repo = _History()..breakList = true;
      final cubit = ChatHistoryCubit(repo);
      await expectLater(cubit.load(), throwsStateError);
      expect(cubit.state.readError, isFalse);

      repo
        ..breakList = false
        ..breakCreate = true;
      await expectLater(cubit.create(), throwsStateError);
      expect(cubit.state.writeError, isFalse);
      cubit.finishCreation();
      expect(cubit.state.busy, isFalse);
      await cubit.close();
    },
  );
}
