import '../entities/catalog_import.dart';
import '../entities/catalog_snapshot.dart';

/// Data-layer serialization boundary for catalog transfer documents.
abstract interface class CatalogCodec {
  CatalogImport decodeImport(String source);
  CatalogSnapshot decodeSnapshot(String source);
  String encodeSnapshot(CatalogSnapshot snapshot);
}
