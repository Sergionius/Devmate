import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:flutter_test/flutter_test.dart';

/// Example of feature-specific error specialization: a feature extends a
/// shared failure category with its own type.
final class ChatNetworkFailure extends NetworkFailure {
  const ChatNetworkFailure({super.message})
    : super(AppFailureCode.networkBadResponse);
}

void main() {
  group('Success', () {
    test('exposes its value and reports success', () {
      const result = Result<int>.success(7);

      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.valueOrNull, 7);
      expect(result.failureOrNull, isNull);
    });

    test('dispatches to the success branch', () {
      const result = Result<int>.success(3);

      expect(result.when(success: (value) => value * 2, failure: (_) => -1), 6);
      expect(result.fold((value) => 'ok $value', (_) => 'failed'), 'ok 3');
    });
  });

  group('Failure', () {
    test('exposes its failure and reports failure', () {
      const failure = StorageFailure.read();
      const result = Result<int>.failure(failure);

      expect(result.isSuccess, isFalse);
      expect(result.isFailure, isTrue);
      expect(result.valueOrNull, isNull);
      expect(result.failureOrNull, same(failure));
    });

    test('dispatches to the failure branch', () {
      const result = Result<int>.failure(NetworkFailure.timeout());

      expect(
        result.when(
          success: (value) => value,
          failure: (failure) => failure.code,
        ),
        AppFailureCode.networkTimeout,
      );
    });
  });

  group('Operations without a return value', () {
    test('a completed operation yields a success Result<void>', () {
      final result = saveOperation(succeed: true);

      expect(result.isSuccess, isTrue);
    });

    test('a failed operation yields a failure Result<void>', () {
      final result = saveOperation(succeed: false);

      expect(result.isFailure, isTrue);
      expect(result.failureOrNull, isA<StorageFailure>());
      expect(
        result.when(
          success: (_) => 'saved',
          failure: (failure) => failure.code,
        ),
        AppFailureCode.storageWrite,
      );
    });

    test('voidSuccess produces a success Result<void>', () {
      final result = Result.voidSuccess();

      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
    });
  });

  group('Typed failures', () {
    test('each shared category extends AppFailure with its code', () {
      const failures = <AppFailure>[
        StorageFailure.unavailable(),
        ValidationFailure.malformed(),
        NetworkFailure.requestFailed(),
        ConfigurationFailure.missing(),
        CancellationFailure(),
      ];

      expect(failures.map((failure) => failure.code), <AppFailureCode>[
        AppFailureCode.storageUnavailable,
        AppFailureCode.validation,
        AppFailureCode.networkRequestFailed,
        AppFailureCode.configurationMissing,
        AppFailureCode.cancelled,
      ]);
    });

    test('feature-specific failures specialize a shared category', () {
      const AppFailure failure = ChatNetworkFailure(
        message: 'provider rejected the payload',
      );

      expect(failure, isA<NetworkFailure>());
      expect(failure.code, AppFailureCode.networkBadResponse);
      expect(failure.message, 'provider rejected the payload');
    });

    test('failure toString stays sanitized and non-localized', () {
      const failure = ConfigurationFailure.missing(
        message: 'API key is not configured',
      );

      final description = failure.toString();

      expect(description, contains('configurationMissing'));
      expect(description, contains('API key is not configured'));
    });
  });

  group('Sealed exhaustiveness', () {
    test('a switch over Result covers both variants without a default', () {
      String describe(Result<int> result) => switch (result) {
        Success(value: final value) => 'ok $value',
        Failure() => 'failed',
      };

      expect(describe(const Result<int>.success(1)), 'ok 1');
      expect(
        describe(const Result<int>.failure(CancellationFailure())),
        'failed',
      );
    });
  });

  group('Pattern-matching consumption convention', () {
    test('an if-case short-circuits failures with a destructured failure', () {
      AppFailureCode? consumed(Result<int> result) {
        if (result case Failure<int>(:final failure)) {
          return failure.code;
        }
        return null;
      }

      expect(
        consumed(const Result<int>.failure(StorageFailure.read())),
        AppFailureCode.storageRead,
      );
      expect(consumed(const Result<int>.success(4)), isNull);
    });

    test(
      'a destructuring switch extracts the success value or the failure',
      () {
        final successes = [
          const Result<int>.success(9),
          const Result<int>.failure(ValidationFailure.malformed()),
        ];
        final extracted = <int?>[];
        final codes = <AppFailureCode?>[];
        for (final result in successes) {
          switch (result) {
            case Success<int>(:final value):
              extracted.add(value);
            case Failure<int>(:final failure):
              extracted.add(null);
              codes.add(failure.code);
          }
        }

        expect(extracted, [9, null]);
        expect(codes, [AppFailureCode.validation]);
      },
    );

    test('is-checks distinguish the variants without throwing', () {
      const Result<int> success = Result.success(2);
      const Result<int> failure = Result.failure(StorageFailure.write());

      expect(success, isA<Success<int>>());
      expect(success, isNot(isA<Failure<int>>()));
      expect(failure, isA<Failure<int>>());
      expect(failure.failureOrNull?.code, AppFailureCode.storageWrite);
    });
  });
}

/// Stand-in for a persistence operation that produces no value.
Result<void> saveOperation({required bool succeed}) {
  if (succeed) {
    return Result.voidSuccess();
  }
  return const Result<void>.failure(
    StorageFailure.write(message: 'preferences write rejected'),
  );
}
