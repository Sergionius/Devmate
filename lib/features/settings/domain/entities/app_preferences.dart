/// Flutter-independent values shared by the settings and backup features.
library;

/// Appearance preference selected in settings.
enum AppThemePreference { dark, light, system }

/// Interface language selected in settings.
enum AppLanguage { system, russian, english }

/// Complete, resolved application preferences snapshot.
class AppPreferences {
  const AppPreferences({
    required this.language,
    required this.theme,
    required this.aiDisabled,
  });

  final AppLanguage language;
  final AppThemePreference theme;
  final bool aiDisabled;

  AppPreferences copyWith({
    AppLanguage? language,
    AppThemePreference? theme,
    bool? aiDisabled,
  }) => AppPreferences(
    language: language ?? this.language,
    theme: theme ?? this.theme,
    aiDisabled: aiDisabled ?? this.aiDisabled,
  );

  @override
  bool operator ==(Object other) =>
      other is AppPreferences &&
      other.language == language &&
      other.theme == theme &&
      other.aiDisabled == aiDisabled;

  @override
  int get hashCode => Object.hash(language, theme, aiDisabled);
}

/// Partial preferences payload from a backup.
///
/// A null instance means the backup omitted preferences entirely. Null fields
/// mean that individual setting was absent and must retain its current value.
class AppPreferencesBackup {
  const AppPreferencesBackup({this.language, this.theme, this.aiDisabled});

  final AppLanguage? language;
  final AppThemePreference? theme;
  final bool? aiDisabled;

  bool get isEmpty => language == null && theme == null && aiDisabled == null;

  @override
  bool operator ==(Object other) =>
      other is AppPreferencesBackup &&
      other.language == language &&
      other.theme == theme &&
      other.aiDisabled == aiDisabled;

  @override
  int get hashCode => Object.hash(language, theme, aiDisabled);
}
