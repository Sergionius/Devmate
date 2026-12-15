import 'package:devmate/core/result/result.dart';

Future<T> requireSuccess<T>(Future<Result<T>> operation) async {
  final result = await operation;
  if (result.failureOrNull case final failure?) {
    throw StateError('Expected operation to succeed, got $failure');
  }
  return result.valueOrNull as T;
}
