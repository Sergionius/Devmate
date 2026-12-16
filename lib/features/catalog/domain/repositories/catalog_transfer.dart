import '../../../../core/result/result.dart';
import '../entities/catalog_import.dart';
import '../entities/catalog_snapshot.dart';

/// Typed catalog backup, import, merge, and reset operations.
abstract interface class CatalogTransfer {
  CatalogSnapshot exportSnapshot();
  Future<Result<void>> replaceWithImport(CatalogImport catalog);
  Future<Result<void>> restoreSnapshot(CatalogSnapshot snapshot);
  Future<Result<void>> mergeImport(CatalogImport catalog);
  Future<Result<void>> resetCatalog();
}
