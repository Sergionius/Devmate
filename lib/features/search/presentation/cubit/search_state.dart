import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/usecases/search_catalog.dart';

part 'search_state.freezed.dart';

/// Immutable display state of the catalog search.
///
/// [query] and [includeAnswers] mirror the screen's search field and
/// filter chip; [results] is the last computed match set for that input.
/// Free text stays in the screen's controller and only the trimmed query
/// enters this state.
@freezed
abstract class SearchState with _$SearchState {
  const factory SearchState({
    @Default('') String query,
    @Default(false) bool includeAnswers,
    @Default(CatalogSearchResults([], [])) CatalogSearchResults results,
  }) = _SearchState;
}
