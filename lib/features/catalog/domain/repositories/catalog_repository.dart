import 'catalog_editor.dart';
import 'catalog_reader.dart';
import 'catalog_transfer.dart';

/// Aggregate catalog contract combining the narrow catalog capabilities.
///
/// It exists for application composition, which registers one authoritative
/// repository instance and exposes it to features through the narrower
/// [CatalogReader], [CatalogEditor], and [CatalogTransfer] contracts. New
/// feature dependencies should always declare the narrow capability they
/// actually need.
///
/// Every operation inherited from [CatalogReader], [CatalogEditor], and
/// [CatalogTransfer] respects the repository initialization barrier: against
/// a persistent catalog that was never successfully loaded
/// ([CatalogInitialization.unread] or [CatalogInitialization.failed])
/// mutations, transfers, resets, and exports are rejected instead of
/// operating on unread storage, and the typed loading entry point is
/// [CatalogReader.loadSnapshot].
abstract interface class CatalogRepository
    implements CatalogReader, CatalogEditor, CatalogTransfer {}
