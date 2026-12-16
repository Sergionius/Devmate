import '../../../../core/result/result.dart';
import '../entities/llm_error_kind.dart';
import '../entities/llm_settings.dart';
import '../entities/search_configuration.dart';

class SearchTestResult {
  const SearchTestResult({this.success = false, this.httpStatus});
  final bool success;
  final String? httpStatus;
}

abstract interface class ConnectionTester {
  Future<Result<LlmErrorKind?>> testLlm(LlmSettings settings);
  Future<Result<SearchTestResult>> testSearch(SearchConfiguration settings);
}
