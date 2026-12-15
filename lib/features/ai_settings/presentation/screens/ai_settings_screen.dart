import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/widgets/platform_ui.dart';
import '../../../../core/widgets/settings_scaffold.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/entities/llm_error_kind.dart';
import '../../domain/entities/llm_settings.dart';
import '../../domain/entities/search_configuration.dart';
import '../../domain/repositories/ai_settings_repository.dart';
import '../../domain/repositories/connection_tester.dart';
import '../cubit/ai_settings_cubit.dart';
import '../cubit/ai_settings_state.dart';

class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({
    super.key,
    required this.settingsRepository,
    required this.connectionTester,
  });

  final AiSettingsRepository settingsRepository;
  final ConnectionTester connectionTester;

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late final AiSettingsCubit _cubit;
  LlmPreset get _preset => presetById(_cubit.state.presetId) ?? llmPresets.last;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  late final TextEditingController _apiKey;
  late final TextEditingController _exaKey;
  late final TextEditingController _braveKey;
  late final TextEditingController _tavilyKey;
  String get _searchProvider => _cubit.state.searchProvider.id;
  TextEditingController get _selectedSearchKey => switch (_searchProvider) {
    'brave' => _braveKey,
    'tavily' => _tavilyKey,
    _ => _exaKey,
  };
  bool _loading = true;
  String? _testResult;
  String? _llmTestResult;
  String? _searchTestResult;

  @override
  void initState() {
    super.initState();
    _cubit = AiSettingsCubit(
      widget.settingsRepository,
      widget.connectionTester,
    );
    _baseUrl = TextEditingController();
    _model = TextEditingController();
    _apiKey = TextEditingController();
    _exaKey = TextEditingController();
    _braveKey = TextEditingController();
    _tavilyKey = TextEditingController();
    _load();
  }

  Future<void> _load() async {
    try {
      final values = await _cubit.load();
      if (values == null) throw StateError('Unable to load settings');
      final settings = values.settings;
      final exaKey = values.search.exaKey;
      final braveKey = values.search.braveKey;
      final tavilyKey = values.search.tavilyKey;
      if (!mounted) return;
      setState(() {
        _baseUrl.text = settings.baseUrl;
        _model.text = settings.model;
        _apiKey.text = settings.apiKey;
        _exaKey.text = exaKey;
        _braveKey.text = braveKey;
        _tavilyKey.text = tavilyKey;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _testResult = context.l10n.settingsLoadError;
      });
    }
  }

  @override
  void dispose() {
    _cubit.close();
    _baseUrl.dispose();
    _model.dispose();
    _apiKey.dispose();
    _exaKey.dispose();
    _braveKey.dispose();
    _tavilyKey.dispose();
    super.dispose();
  }

  void _applyPreset(LlmPreset preset) {
    if (preset == _preset) return;
    if (!kIsWeb && Theme.of(context).platform == TargetPlatform.iOS) {
      DevmateHaptics.selection();
    }
    _cubit.selectPreset(preset.id);
    setState(() {
      if (preset.id != 'custom') {
        _baseUrl.text = preset.baseUrl;
        _model.text = preset.defaultModel;
      }
      _testResult = null;
      _llmTestResult = null;
    });
  }

  static const _searchProviders = <String, String>{
    'exa': 'Exa',
    'brave': 'Brave Search',
    'tavily': 'Tavily',
  };

  void _applySearchProvider(String provider) {
    if (provider == _searchProvider) return;
    if (!kIsWeb && Theme.of(context).platform == TargetPlatform.iOS) {
      DevmateHaptics.selection();
    }
    _cubit.selectSearchProvider(SearchProvider.parse(provider)!);
    setState(() {
      _searchTestResult = null;
    });
  }

  LlmSettings _collect() => LlmSettings(
    baseUrl: _baseUrl.text,
    model: _model.text,
    apiKey: _apiKey.text,
  );

  AiSettingsValues _values() => AiSettingsValues(
    settings: _collect(),
    search: SearchConfiguration(
      provider: SearchProvider.parse(_searchProvider)!,
      exaKey: _exaKey.text,
      braveKey: _braveKey.text,
      tavilyKey: _tavilyKey.text,
    ),
  );

  Future<void> _save() async {
    setState(() {
      _testResult = null;
      _llmTestResult = null;
      _searchTestResult = null;
    });
    try {
      if (!await _cubit.save(_values())) {
        throw StateError('Unable to save settings');
      }
      if (!mounted) return;
      showDevmateNotice(
        context,
        context.l10n.settingsSaved,
        kind: DevmateNoticeKind.success,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _testResult = context.l10n.settingsSaveError);
    }
  }

  Future<void> _test() async {
    final settings = _collect();
    if (!settings.isConfigured) {
      setState(() => _llmTestResult = context.l10n.fillAllFields);
      return;
    }
    setState(() {
      _llmTestResult = null;
    });

    final result = await _cubit.testConnection(settings);
    if (!mounted) return;
    setState(() {
      final error = result.valueOrNull;
      _llmTestResult = result.isFailure
          ? context.llmErrorText(LlmErrorKind.connection)
          : error == null
          ? context.l10n.llmTestOk
          : context.llmErrorText(error);
    });
  }

  Future<void> _testSearch() async {
    final provider = _searchProvider;
    if (_selectedSearchKey.text.trim().isEmpty) {
      setState(() => _searchTestResult = context.l10n.exaKeyMissing);
      return;
    }
    setState(() {
      _searchTestResult = null;
    });
    try {
      final result = await _cubit.testSearch(_values().search);
      if (!mounted || provider != _searchProvider) return;
      if (result.isFailure) {
        setState(() => _searchTestResult = context.l10n.exaTestFailed);
        return;
      }
      final test = result.valueOrNull!;
      final status = test.httpStatus;
      setState(
        () => _searchTestResult = test.success
            ? context.l10n.searchTestOk
            : status == null
            ? context.l10n.exaTestFailed
            : context.l10n.searchTestHttpError(
                _searchProviders[provider]!,
                status,
              ),
      );
    } catch (_) {
      if (mounted && provider == _searchProvider) {
        setState(() => _searchTestResult = context.l10n.exaTestFailed);
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AiSettingsCubit, AiSettingsState>(
        bloc: _cubit,
        builder: (context, state) => Scaffold(
          appBar: settingsAppBar(context, context.l10n.settingsAiTitle),
          body: _loading
              ? const Center(child: DevmateSpinner(size: 28, strokeWidth: 2.5))
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 40),
                      children: [
                        Eyebrow(
                          context.l10n.settingsEyebrow,
                          color: context.colors.muted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.l10n.keyPrivacyNote,
                          style: TextStyle(
                            color: context.colors.muted,
                            height: 1.5,
                          ),
                        ),
                        if (kIsWeb) ...[
                          const SizedBox(height: 8),
                          Text(
                            context.l10n.webCorsNote,
                            style: TextStyle(
                              color: context.colors.lavender,
                              height: 1.5,
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        DevmateChoiceField<LlmPreset>(
                          label: context.l10n.providerLabel,
                          value: _preset,
                          options: [
                            for (final preset in llmPresets)
                              (
                                preset,
                                kIsWeb && preset.worksInBrowser
                                    ? '${context.presetLabel(preset)} '
                                          '${context.l10n.worksInBrowserSuffix}'
                                    : context.presetLabel(preset),
                              ),
                          ],
                          selectedLabel: context.presetLabel(_preset),
                          onChanged: _applyPreset,
                          cancelLabel: context.l10n.cancelAction,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _baseUrl,
                          decoration: devmateFieldDecoration(
                            context,
                            label: context.l10n.baseUrlLabel,
                            hint: context.l10n.baseUrlHint,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _model,
                          decoration: devmateFieldDecoration(
                            context,
                            label: context.l10n.modelLabel,
                            hint: context.l10n.modelHint,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _apiKey,
                          obscureText: true,
                          decoration: devmateFieldDecoration(
                            context,
                            label: context.l10n.apiKeyLabel,
                            hint: context.l10n.apiKeyHint,
                          ),
                        ),
                        const SizedBox(height: 16),
                        DevmateChoiceField<String>(
                          label: context.l10n.searchProviderLabel,
                          value: _searchProvider,
                          options: [
                            for (final entry in _searchProviders.entries)
                              (entry.key, entry.value),
                          ],
                          onChanged: _applySearchProvider,
                          cancelLabel: context.l10n.cancelAction,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          key: ValueKey(_searchProvider),
                          controller: _selectedSearchKey,
                          obscureText: true,
                          decoration: devmateFieldDecoration(
                            context,
                            label: context.l10n.searchKeyLabel,
                            hint: context.l10n.searchKeyHint,
                          ),
                        ),
                        if (kIsWeb && _searchProvider == 'brave') ...[
                          const SizedBox(height: 8),
                          Text(
                            context.l10n.braveWebNote,
                            style: TextStyle(
                              color: context.colors.lavender,
                              height: 1.5,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          context.l10n.exaPrivacyNote,
                          style: TextStyle(
                            color: context.colors.muted,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: state.saving ? null : _save,
                          child: Text(
                            state.saving
                                ? context.l10n.saving
                                : context.l10n.save,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: state.testing ? null : _test,
                          child: Text(
                            state.testing
                                ? context.l10n.testing
                                : context.l10n.testConnection,
                          ),
                        ),
                        if (_llmTestResult != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _llmTestResult!,
                            style: TextStyle(
                              color: _llmTestResult!.endsWith('✓')
                                  ? context.colors.accent
                                  : context.colors.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: state.testing ? null : _testSearch,
                          child: Text(context.l10n.testSearchConnection),
                        ),
                        if (_searchTestResult != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _searchTestResult!,
                            style: TextStyle(
                              color: _searchTestResult!.endsWith('✓')
                                  ? context.colors.accent
                                  : context.colors.error,
                            ),
                          ),
                        ],
                        if (_testResult != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            _testResult!,
                            style: TextStyle(
                              color: _testResult!.endsWith('✓')
                                  ? context.colors.accent
                                  : context.colors.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        ),
      );
}
