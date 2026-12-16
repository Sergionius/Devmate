import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/features/ai_settings/domain/entities/search_configuration.dart';
import 'package:devmate/features/chat/data/datasources/chat_tools.dart';
import 'package:devmate/features/chat/data/repositories/connection_tester_impl.dart';
import 'package:flutter_test/flutter_test.dart';

class _Tools extends ChatTools {
  _Tools(this.response, {this.failure}) : super();

  final String response;
  final Exception? failure;
  bool disposed = false;

  @override
  Future<String> execute(String name, String rawArguments) async {
    if (failure case final failure?) throw failure;
    return response;
  }

  @override
  void dispose() => disposed = true;
}

void main() {
  const settings = SearchConfiguration(
    provider: SearchProvider.brave,
    braveKey: 'secret',
  );

  test(
    'returns success for a valid search result and disposes tools',
    () async {
      late _Tools tools;
      final tester = ConnectionTesterImpl(
        searchToolsFactory: (configuration) {
          expect(configuration, settings);
          return tools = _Tools('[{"title":"Flutter docs"}]');
        },
      );

      final result = await tester.testSearch(settings);

      expect(result.valueOrNull?.success, isTrue);
      expect(tools.disposed, isTrue);
    },
  );

  test(
    'preserves HTTP status from a provider error and disposes tools',
    () async {
      late _Tools tools;
      final tester = ConnectionTesterImpl(
        searchToolsFactory: (_) => tools = _Tools('{"error":"HTTP 429"}'),
      );

      final result = await tester.testSearch(settings);

      expect(result.valueOrNull?.success, isFalse);
      expect(result.valueOrNull?.httpStatus, '429');
      expect(tools.disposed, isTrue);
    },
  );

  test('maps an unexpected search exception to a sanitized failure', () async {
    late _Tools tools;
    final tester = ConnectionTesterImpl(
      searchToolsFactory: (_) =>
          tools = _Tools('', failure: Exception('secret')),
    );

    final result = await tester.testSearch(settings);

    expect(result.failureOrNull, isA<NetworkFailure>());
    expect(result.failureOrNull.toString(), isNot(contains('secret')));
    expect(tools.disposed, isTrue);
  });
}
