import 'dart:convert';

import 'package:injectable/injectable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../ai_settings/domain/entities/search_configuration.dart';
import '../../../ai_settings/domain/repositories/connection_tester.dart';
import '../datasources/chat_tools.dart';
import '../datasources/llm_chat_provider.dart';

ChatTools _createSearchTools(SearchConfiguration settings) =>
    ChatTools(searchConfiguration: settings);

@LazySingleton(as: ConnectionTester)
class ConnectionTesterImpl implements ConnectionTester {
  const ConnectionTesterImpl({this.searchToolsFactory});

  final ChatTools Function(SearchConfiguration settings)? searchToolsFactory;

  @override
  Future<Result<LlmErrorKind?>> testLlm(LlmSettings settings) async =>
      Result.success(await testLlmConnection(settings));

  @override
  Future<Result<SearchTestResult>> testSearch(
    SearchConfiguration settings,
  ) async {
    final tools = (searchToolsFactory ?? _createSearchTools)(settings);
    try {
      final result = await tools.execute(
        'search_web',
        '{"query":"Flutter documentation"}',
      );
      final decoded = jsonDecode(result);
      final error = decoded is Map<String, dynamic> ? decoded['error'] : null;
      if (error == null) {
        return const Result.success(SearchTestResult(success: true));
      }
      final status = error is String
          ? RegExp(r'HTTP (\d{3})').firstMatch(error)?.group(1)
          : null;
      return Result.success(SearchTestResult(httpStatus: status));
    } on Exception {
      return const Result.failure(NetworkFailure.requestFailed());
    } finally {
      tools.dispose();
    }
  }
}
