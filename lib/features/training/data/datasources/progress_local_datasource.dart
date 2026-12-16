import 'dart:convert';

import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/usecases/record_answer.dart';

/// Raw storage for training scores.
abstract interface class ProgressLocalDatasource {
  /// Persisted scores, keyed by stable question id.
  Future<Map<String, int>> load();

  Future<void> save(Map<String, int> scores);
}

/// SharedPreferences-backed storage for the training progress.
///
/// The key name and value shape are part of the persisted contract with
/// previous application versions and must not change: `devmate.progress.v1`
/// holds `{"<questionId>": 5|10}` — no migration is needed for data written
/// by earlier versions. Undecodable documents fall back to empty progress
/// and entries with unexpected values are dropped, instead of crashing
/// startup.
@LazySingleton(as: ProgressLocalDatasource)
class LocalProgressDatasource implements ProgressLocalDatasource {
  /// Storage opens lazily on the first access so that constructing the
  /// datasource never requires a configured platform.
  LocalProgressDatasource();

  /// Alternative storage, mainly for tests.
  LocalProgressDatasource.withPreferences(SharedPreferencesAsync preferences)
    : _injected = preferences;

  SharedPreferencesAsync? _injected;
  SharedPreferencesAsync? _default;

  SharedPreferencesAsync get _preferences =>
      _injected ??= _default ??= SharedPreferencesAsync();

  static const _key = 'devmate.progress.v1';

  @override
  Future<Map<String, int>> load() async {
    final raw = await _preferences.getString(_key);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      return {
        for (final entry in decoded.entries)
          if (entry.value is int && isValidScore(entry.value as int))
            entry.key: entry.value as int,
      };
    } on FormatException {
      return {};
    }
  }

  @override
  Future<void> save(Map<String, int> scores) async {
    await _preferences.setString(_key, jsonEncode(scores));
  }
}
