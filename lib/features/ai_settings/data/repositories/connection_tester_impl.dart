import 'dart:convert';

import 'package:injectable/injectable.dart';

import '../../../chat/data/datasources/chat_tools.dart';
import '../../../chat/data/datasources/llm_chat_provider.dart';
import '../../domain/entities/llm_settings.dart';
import '../../domain/repositories/connection_tester.dart';

@LazySingleton(as: ConnectionTester)
class ConnectionTesterImpl implements ConnectionTester {
  const ConnectionTesterImpl();

  @override
  Future<LlmErrorKind?> testLlm(LlmSettings settings) =>
      testLlmConnection(settings);

  @override
  Future<SearchTestResult> testSearch({
    required String exaKey,
    required String braveKey,
    required String tavilyKey,
    required String provider,
  }) async {
    final tools = ChatTools(
      exaKey: exaKey.trim(),
      braveKey: braveKey.trim(),
      tavilyKey: tavilyKey.trim(),
      searchProvider: provider,
    );
    try {
      final result = await tools.execute(
        'search_web',
        '{"query":"Flutter documentation"}',
      );
      final decoded = jsonDecode(result);
      final error = decoded is Map<String, dynamic> ? decoded['error'] : null;
      if (error == null) return const SearchTestResult(success: true);
      final status = error is String
          ? RegExp(r'HTTP (\d{3})').firstMatch(error)?.group(1)
          : null;
      return SearchTestResult(httpStatus: status);
    } finally {
      tools.dispose();
    }
  }
}
