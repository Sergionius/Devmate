import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../core/widgets/platform_ui.dart';
import '../core/widgets/settings_scaffold.dart';
import '../data/chat_tools.dart';
import '../data/llm_chat_provider.dart';
import '../data/llm_settings.dart';
import '../l10n/l10n.dart';

class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key, required this.settingsRepository});

  final LlmSettingsRepository settingsRepository;

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late LlmPreset _preset;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  late final TextEditingController _apiKey;
  late final TextEditingController _exaKey;
  late final TextEditingController _braveKey;
  late final TextEditingController _tavilyKey;
  String _searchProvider = 'exa';
  TextEditingController get _selectedSearchKey => switch (_searchProvider) {
    'brave' => _braveKey,
    'tavily' => _tavilyKey,
    _ => _exaKey,
  };
  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  String? _testResult;
  String? _llmTestResult;
  String? _searchTestResult;

  @override
  void initState() {
    super.initState();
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
      final settings = await widget.settingsRepository.load();
      final exaKey = await widget.settingsRepository.loadExaKey();
      final braveKey = await widget.settingsRepository.loadBraveKey();
      final tavilyKey = await widget.settingsRepository.loadTavilyKey();
      final searchProvider = await widget.settingsRepository
          .loadSearchProvider();
      if (!mounted) return;
      setState(() {
        _preset =
            widget.settingsRepository.detectPreset(settings) ?? llmPresets.last;
        _baseUrl.text = settings.baseUrl;
        _model.text = settings.model;
        _apiKey.text = settings.apiKey;
        _exaKey.text = exaKey;
        _braveKey.text = braveKey;
        _tavilyKey.text = tavilyKey;
        _searchProvider = ['exa', 'brave', 'tavily'].contains(searchProvider)
            ? searchProvider
            : 'exa';
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _preset = llmPresets.last;
        _loading = false;
        _testResult = context.l10n.settingsLoadError;
      });
    }
  }

  @override
  void dispose() {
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
    setState(() {
      _preset = preset;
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
    setState(() {
      _searchProvider = provider;
      _searchTestResult = null;
    });
  }

  LlmSettings _collect() => LlmSettings(
    baseUrl: _baseUrl.text,
    model: _model.text,
    apiKey: _apiKey.text,
  );

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _testResult = null;
      _llmTestResult = null;
      _searchTestResult = null;
    });
    try {
      await widget.settingsRepository.save(_collect());
      await widget.settingsRepository.saveExaKey(_exaKey.text);
      await widget.settingsRepository.saveBraveKey(_braveKey.text);
      await widget.settingsRepository.saveTavilyKey(_tavilyKey.text);
      await widget.settingsRepository.saveSearchProvider(_searchProvider);
      if (!mounted) return;
      showDevmateNotice(
        context,
        context.l10n.settingsSaved,
        kind: DevmateNoticeKind.success,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _testResult = context.l10n.settingsSaveError);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _test() async {
    final settings = _collect();
    if (!settings.isConfigured) {
      setState(() => _llmTestResult = context.l10n.fillAllFields);
      return;
    }
    setState(() {
      _testing = true;
      _llmTestResult = null;
    });

    final error = await testLlmConnection(settings);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _llmTestResult = error == null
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
      _testing = true;
      _searchTestResult = null;
    });
    final tools = ChatTools(
      exaKey: _exaKey.text.trim(),
      braveKey: _braveKey.text.trim(),
      tavilyKey: _tavilyKey.text.trim(),
      searchProvider: provider,
    );
    try {
      final result = await tools.execute(
        'search_web',
        '{"query":"Flutter documentation"}',
      );
      if (!mounted || provider != _searchProvider) return;
      final decoded = jsonDecode(result);
      final error = decoded is Map<String, dynamic> ? decoded['error'] : null;
      final status = error is String
          ? RegExp(r'HTTP (\d{3})').firstMatch(error)?.group(1)
          : null;
      setState(
        () => _searchTestResult = error == null
            ? context.l10n.searchTestOk
            : status == null
            ? context.l10n.exaTestFailed
            : context.l10n.searchTestHttpError(
                _searchProviders[provider]!,
                status,
              ),
      );
    } finally {
      tools.dispose();
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
                    style: TextStyle(color: context.colors.muted, height: 1.5),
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
                    style: TextStyle(color: context.colors.muted, height: 1.5),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _saving ? context.l10n.saving : context.l10n.save,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _testing ? null : _test,
                    child: Text(
                      _testing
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
                    onPressed: _testing ? null : _testSearch,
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
  );
}
