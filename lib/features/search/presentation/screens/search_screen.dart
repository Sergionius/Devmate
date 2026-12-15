import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/l10n.dart';
import '../../../catalog/domain/repositories/catalog_repository.dart';
import '../cubit/search_cubit.dart';
import '../cubit/search_state.dart';

/// Library search: matches topics and questions, optionally in answers.
///
/// The text field controller stays in this screen; trimmed queries flow
/// into the screen-scoped [SearchCubit], which publishes results and
/// refreshes them when the shared catalog changes.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.catalog});

  final CatalogRepository catalog;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  late final SearchCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = SearchCubit(widget.catalog);
    _controller.addListener(_onQueryChanged);
  }

  void _onQueryChanged() => _cubit.setQuery(_controller.text.trim());

  @override
  void dispose() {
    _controller.removeListener(_onQueryChanged);
    _controller.dispose();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.searchTitle)),
    body: BlocBuilder<SearchCubit, SearchState>(
      bloc: _cubit,
      builder: (context, searchState) {
        final results = searchState.results;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
              children: [
                TextField(
                  controller: _controller,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: context.l10n.searchHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: searchState.query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: context.l10n.searchClear,
                            onPressed: _controller.clear,
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilterChip(
                    label: Text(context.l10n.searchAnswers),
                    selected: searchState.includeAnswers,
                    onSelected: _cubit.setIncludeAnswers,
                  ),
                ),
                const SizedBox(height: 20),
                if (searchState.query.isEmpty)
                  Text(context.l10n.searchStart)
                else if (results.topics.isEmpty && results.questions.isEmpty)
                  Text(context.l10n.searchEmpty)
                else ...[
                  if (results.topics.isNotEmpty) ...[
                    Text(
                      context.l10n.searchTopics,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final topic in results.topics)
                      ListTile(
                        title: Text(topic.title),
                        subtitle: Text(
                          topic.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => context.push(
                          '/topic/${Uri.encodeComponent(topic.id)}',
                        ),
                      ),
                    const SizedBox(height: 20),
                  ],
                  if (results.questions.isNotEmpty) ...[
                    Text(
                      context.l10n.searchQuestions,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final hit in results.questions)
                      ListTile(
                        title: Text(hit.question.prompt),
                        subtitle: Text(
                          hit.inAnswer
                              ? '${hit.topic.title} · ${hit.question.answer}'
                              : hit.topic.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => context.push(
                          '/topic/${Uri.encodeComponent(hit.topic.id)}/practice/${hit.index}',
                        ),
                      ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}
