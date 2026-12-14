/// Flutter-independent settings values shared by every layer.
///
/// Domain intentionally knows nothing about `Locale` or `ThemeMode`:
/// conversions to Flutter types live in the Presentation layer.
library;

/// Appearance preference selected in settings.
enum AppThemePreference {
  dark('dark'),
  light('light'),
  system('system');

  const AppThemePreference(this.code);

  /// Stable storage/backup code.
  final String code;

  static AppThemePreference fromCode(String? code) =>
      AppThemePreference.values.firstWhere(
        (theme) => theme.code == code,
        orElse: () => AppThemePreference.dark,
      );
}

/// Interface language selected in settings.
enum AppLanguage {
  system(null),
  russian('ru'),
  english('en');

  const AppLanguage(this.code);

  /// Stable storage/backup code; `null` for the system default.
  final String? code;

  static AppLanguage fromCode(String? code) => AppLanguage.values.firstWhere(
    (language) => language.code == code,
    orElse: () => AppLanguage.system,
  );
}
