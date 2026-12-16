/// Supported web-search providers.
enum SearchProvider {
  exa('exa'),
  brave('brave'),
  tavily('tavily');

  const SearchProvider(this.id);

  final String id;

  static SearchProvider? parse(String value) => switch (value) {
    'exa' => SearchProvider.exa,
    'brave' => SearchProvider.brave,
    'tavily' => SearchProvider.tavily,
    _ => null,
  };
}

/// The selected provider and independently stored credentials for search.
///
/// Credentials are intentionally kept out of Cubit state and this type does
/// not expose them through a custom string representation.
class SearchConfiguration {
  const SearchConfiguration({
    this.provider = SearchProvider.exa,
    this.exaKey = '',
    this.braveKey = '',
    this.tavilyKey = '',
  });

  final SearchProvider provider;
  final String exaKey;
  final String braveKey;
  final String tavilyKey;

  SearchConfiguration copyWith({
    SearchProvider? provider,
    String? exaKey,
    String? braveKey,
    String? tavilyKey,
  }) => SearchConfiguration(
    provider: provider ?? this.provider,
    exaKey: exaKey ?? this.exaKey,
    braveKey: braveKey ?? this.braveKey,
    tavilyKey: tavilyKey ?? this.tavilyKey,
  );

  String get selectedKey => switch (provider) {
    SearchProvider.exa => exaKey,
    SearchProvider.brave => braveKey,
    SearchProvider.tavily => tavilyKey,
  };
}
