class LlmSettings {
  const LlmSettings({
    required this.baseUrl,
    required this.model,
    required this.apiKey,
  });

  final String baseUrl;
  final String model;
  final String apiKey;

  bool get isConfigured =>
      baseUrl.trim().isNotEmpty &&
      model.trim().isNotEmpty &&
      apiKey.trim().isNotEmpty;

  LlmSettings copyWith({String? baseUrl, String? model, String? apiKey}) =>
      LlmSettings(
        baseUrl: baseUrl ?? this.baseUrl,
        model: model ?? this.model,
        apiKey: apiKey ?? this.apiKey,
      );

  Map<String, String> toMap() => {
    'baseUrl': baseUrl,
    'model': model,
    'apiKey': apiKey,
  };

  static LlmSettings fromMap(Map<String, String> map) => LlmSettings(
    baseUrl: map['baseUrl'] ?? '',
    model: map['model'] ?? '',
    apiKey: map['apiKey'] ?? '',
  );
}

class LlmPreset {
  const LlmPreset(
    this.id,
    this.label,
    this.baseUrl,
    this.defaultModel, {
    this.worksInBrowser = false,
  });

  final String id;
  final String label;
  final String baseUrl;
  final String defaultModel;
  final bool worksInBrowser;
}

const llmPresets = <LlmPreset>[
  LlmPreset(
    'zaiCoding',
    'z.ai GLM Coding (subscription)',
    'https://api.z.ai/api/coding/paas/v4',
    'glm-5.3-flash',
  ),
  LlmPreset(
    'zai',
    'z.ai API (pay-as-you-go)',
    'https://api.z.ai/api/paas/v4',
    'glm-5.3-flash',
  ),
  LlmPreset(
    'openai',
    'OpenAI',
    'https://api.openai.com/v1',
    'gpt-4.1-mini',
    worksInBrowser: true,
  ),
  LlmPreset(
    'openrouter',
    'OpenRouter',
    'https://openrouter.ai/api/v1',
    'openai/gpt-4o-mini',
    worksInBrowser: true,
  ),
  LlmPreset(
    'deepseek',
    'DeepSeek',
    'https://api.deepseek.com/v1',
    'deepseek-chat',
  ),
  LlmPreset(
    'groq',
    'Groq',
    'https://api.groq.com/openai/v1',
    'llama-3.3-70b-versatile',
    worksInBrowser: true,
  ),
  LlmPreset(
    'ollama',
    'Ollama (local)',
    'http://localhost:11434/v1',
    'llama3.1',
  ),
  LlmPreset('custom', 'Custom endpoint', '', ''),
];

LlmPreset? presetById(String id) {
  for (final preset in llmPresets) {
    if (preset.id == id) return preset;
  }
  return null;
}
