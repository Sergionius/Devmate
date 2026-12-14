import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/widgets/platform_ui.dart';
import '../../../../core/widgets/settings_scaffold.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/entities/app_preferences.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';

/// Settings overview: interface language, theme, and AI availability.
///
/// Values live in the application-scoped [SettingsCubit]; this screen only
/// renders the current state, forwards user choices to the cubit, and keeps
/// the iOS selection haptic. Loading, persistence, and error handling stay
/// outside the widget.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final SettingsCubit settings;

  void _selectionHaptic(BuildContext context) {
    if (!kIsWeb && Theme.of(context).platform == TargetPlatform.iOS) {
      DevmateHaptics.selection();
    }
  }

  String _themeLabel(BuildContext context, AppThemePreference theme) =>
      switch (theme) {
        AppThemePreference.dark => context.l10n.settingsThemeDark,
        AppThemePreference.light => context.l10n.settingsThemeLight,
        AppThemePreference.system => context.l10n.settingsThemeSystem,
      };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: settingsAppBar(context, context.l10n.settingsTitle, fallback: '/'),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 40),
          children: [
            BlocSelector<SettingsCubit, SettingsState, AppLanguage>(
              bloc: settings,
              selector: (state) => state.language,
              builder: (context, language) => DevmateChoiceField<AppLanguage>(
                label: context.l10n.settingsLanguage,
                value: language,
                options: [
                  (AppLanguage.system, context.l10n.settingsLanguageSystem),
                  (AppLanguage.russian, 'Russian'),
                  (AppLanguage.english, 'English'),
                ],
                onChanged: (value) {
                  if (value == language) return;
                  _selectionHaptic(context);
                  settings.changeLanguage(value);
                },
                cancelLabel: context.l10n.cancelAction,
                iosOutlined: true,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.settingsLanguageRestartNote,
              style: TextStyle(color: context.colors.muted, height: 1.5),
            ),
            const SizedBox(height: 24),
            BlocSelector<SettingsCubit, SettingsState, AppThemePreference>(
              bloc: settings,
              selector: (state) => state.theme,
              builder: (context, theme) =>
                  DevmateChoiceField<AppThemePreference>(
                    label: context.l10n.settingsTheme,
                    value: theme,
                    options: [
                      for (final value in AppThemePreference.values)
                        (value, _themeLabel(context, value)),
                    ],
                    onChanged: (value) {
                      if (value == theme) return;
                      _selectionHaptic(context);
                      settings.changeTheme(value);
                    },
                    cancelLabel: context.l10n.cancelAction,
                    iosOutlined: true,
                  ),
            ),
            const SizedBox(height: 24),
            BlocSelector<SettingsCubit, SettingsState, bool>(
              bloc: settings,
              selector: (state) => state.aiDisabled,
              builder: (context, aiDisabled) => Column(
                children: [
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: CheckboxListTile(
                      value: aiDisabled,
                      onChanged: (disabled) {
                        final resolved = disabled ?? false;
                        if (resolved == aiDisabled) return;
                        _selectionHaptic(context);
                        settings.setAiDisabled(resolved);
                      },
                      title: Text(context.l10n.settingsDisableAi),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        if (!aiDisabled) ...[
                          DevmatePressable(
                            onTap: () => context.push('/settings/ai'),
                            child: ListTile(
                              title: Text(context.l10n.settingsAiSection),
                              subtitle: Text(
                                context.l10n.settingsAiSectionNote,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                            ),
                          ),
                          Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: context.colors.border,
                          ),
                        ],
                        DevmatePressable(
                          onTap: () => context.push('/settings/data'),
                          child: ListTile(
                            title: Text(context.l10n.settingsDataTitle),
                            subtitle: Text(
                              context.l10n.settingsDataSectionNote,
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
