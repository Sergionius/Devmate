import 'dart:async';

import 'package:bloc/bloc.dart';

import '../../domain/repositories/catalog_repository.dart';
import 'catalog_state.dart';

/// Application-scoped observer of the catalog snapshot.
///
/// Created once by the composition root for the whole app run; screens and
/// route builders must never dispose or recreate it. The cubit owns no
/// catalog truth of its own: it starts aligned with the repository
/// snapshot, refreshes whenever the repository reports an applied change,
/// and screens reach mutations and queries through [repository] so all
/// catalog consumers keep working on the same instance. Storage failures
/// are reported through the failing mutation futures and never reach the
/// state.
class CatalogCubit extends Cubit<CatalogState> {
  CatalogCubit(this._repository)
    : super(CatalogState(topics: List.unmodifiable(_repository.topics))) {
    _subscription = _repository.updates.listen((_) => _syncFromRepository());
  }

  final CatalogRepository _repository;
  StreamSubscription<void>? _subscription;

  /// Catalog storage behind this cubit; screens, AI tools and backup
  /// consumers share the same instance so every mutation is observable
  /// through this cubit's state.
  CatalogRepository get repository => _repository;

  /// Reads user topics, extras and overrides from storage into the state.
  Future<void> load() async {
    await _repository.load();
    _syncFromRepository();
  }

  void _syncFromRepository() =>
      emit(CatalogState(topics: List.unmodifiable(_repository.topics)));

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    return super.close();
  }
}
