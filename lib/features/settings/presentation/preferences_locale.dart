import 'package:material_ui/material_ui.dart';

import '../domain/entities/app_preferences.dart';

/// Presentation-side conversions from settings Domain values to Flutter
/// types. Domain stays Flutter-independent; only the UI layer needs
/// `Locale` and `ThemeMode`.
extension AppLanguageLocale on AppLanguage {
  /// `Locale` for a concrete language, `null` when the system default is
  /// selected.
  Locale? get locale => switch (this) {
    AppLanguage.system => null,
    AppLanguage.russian => const Locale('ru'),
    AppLanguage.english => const Locale('en'),
  };
}

extension AppThemePreferenceMode on AppThemePreference {
  /// Material theme mode matching the saved appearance preference.
  ThemeMode get mode => switch (this) {
    AppThemePreference.dark => ThemeMode.dark,
    AppThemePreference.light => ThemeMode.light,
    AppThemePreference.system => ThemeMode.system,
  };
}
