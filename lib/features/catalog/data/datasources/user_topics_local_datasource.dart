import 'dart:convert';

import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Raw JSON storage for user-owned catalog data.
///
/// Values are the persisted `Map<String, dynamic>` documents exactly as
/// they are stored; parsing into entities belongs to the Data layer
/// models/mappers, not to the storage itself.
abstract interface class UserTopicsDataSource {
  /// Stored user topics as raw JSON maps.
  Future<List<Map<String, dynamic>>> load();

  Future<void> save(List<Map<String, dynamic>> topics);

  /// Extra questions appended to built-in topics, keyed by topic id.
  Future<Map<String, List<Map<String, dynamic>>>> loadExtra();

  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra);

  /// Raw overrides document (question edits, deleted ids, topic edits).
  Future<Map<String, dynamic>> loadOverrides();

  Future<void> saveOverrides(Map<String, dynamic> overrides);
}

/// SharedPreferences-backed storage for user topics, extra questions and
/// catalog overrides.
///
/// Key names and value shapes are part of the persisted contract with
/// previous application versions and must not change:
/// `devmate.user_topics.v1`, `devmate.user_questions.v1` and
/// `devmate.catalog_overrides.v1`. Undecodable documents fall back to
/// empty data instead of crashing catalog startup.
@LazySingleton(as: UserTopicsDataSource)
class LocalUserTopicsDataSource implements UserTopicsDataSource {
  /// Storage opens lazily on the first access so that constructing the
  /// datasource never requires a configured platform.
  LocalUserTopicsDataSource();

  /// Alternative storage, mainly for tests.
  LocalUserTopicsDataSource.withPreferences(SharedPreferencesAsync preferences)
    : _injected = preferences;

  SharedPreferencesAsync? _injected;
  SharedPreferencesAsync? _default;

  SharedPreferencesAsync get _preferences =>
      _injected ??= _default ??= SharedPreferencesAsync();

  static const _topicsKey = 'devmate.user_topics.v1';
  static const _extraKey = 'devmate.user_questions.v1';
  static const _overridesKey = 'devmate.catalog_overrides.v1';

  @override
  Future<List<Map<String, dynamic>>> load() async {
    final raw = await _preferences.getString(_topicsKey);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final item in decoded)
          if (item is Map<String, dynamic>) item,
      ];
    } on FormatException {
      return [];
    }
  }

  @override
  Future<void> save(List<Map<String, dynamic>> topics) =>
      _preferences.setString(_topicsKey, jsonEncode(topics));

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadExtra() async {
    final raw = await _preferences.getString(_extraKey);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      return {
        for (final entry in decoded.entries)
          if (entry.value is List)
            entry.key: [
              for (final item in entry.value as List)
                if (item is Map<String, dynamic>) item,
            ],
      };
    } on FormatException {
      return {};
    }
  }

  @override
  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra) =>
      _preferences.setString(_extraKey, jsonEncode(extra));

  @override
  Future<Map<String, dynamic>> loadOverrides() async {
    final raw = await _preferences.getString(_overridesKey);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      return decoded;
    } on FormatException {
      return {};
    }
  }

  @override
  Future<void> saveOverrides(Map<String, dynamic> overrides) =>
      _preferences.setString(_overridesKey, jsonEncode(overrides));
}
