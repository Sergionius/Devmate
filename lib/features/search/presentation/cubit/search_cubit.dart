import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../domain/usecases/search_catalog.dart';
import 'search_state.dart';

/// Screen-scoped manager of the catalog search results.
///
/// Created by the search screen for one visit and closed with it; it owns
/// no catalog truth of its own: the query runs against the shared
/// [CatalogReader] snapshot, and a live subscription re-runs the
/// current search when the catalog changes while the screen is open
/// (matching the previous rebuild-on-notify behavior). Search matching is
/// pure Domain logic; this cubit only keeps the inputs and the results.
@injectable
class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this._catalog) : super(const SearchState()) {
    _subscription = _catalog.updates.listen((_) => _search());
  }

  final CatalogReader _catalog;
  StreamSubscription<void>? _subscription;

  /// Runs the search for a new [query]; an unchanged query is ignored.
  void setQuery(String query) {
    if (state.query == query) return;
    emit(state.copyWith(query: query));
    _search();
  }

  /// Enables or disables matching against reference answers and re-runs
  /// the search.
  void setIncludeAnswers(bool includeAnswers) {
    if (state.includeAnswers == includeAnswers) return;
    emit(state.copyWith(includeAnswers: includeAnswers));
    _search();
  }

  void _search() {
    emit(
      state.copyWith(
        results: searchCatalog(
          _catalog.topics,
          state.query,
          includeAnswers: state.includeAnswers,
        ),
      ),
    );
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    return super.close();
  }
}
