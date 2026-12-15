import '../entities/llm_error_kind.dart';
import '../entities/llm_settings.dart';

class SearchTestResult {
  const SearchTestResult({this.success = false, this.httpStatus});
  final bool success;
  final String? httpStatus;
}

abstract interface class ConnectionTester {
  Future<LlmErrorKind?> testLlm(LlmSettings settings);
  Future<SearchTestResult> testSearch({
    required String exaKey,
    required String braveKey,
    required String tavilyKey,
    required String provider,
  });
}
