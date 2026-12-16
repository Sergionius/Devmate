import 'dart:convert';

import 'package:injectable/injectable.dart';

import '../../domain/entities/catalog_import.dart';
import '../../domain/entities/catalog_snapshot.dart';
import '../../domain/repositories/catalog_codec.dart';
import '../models/catalog_payloads.dart';
import '../models/user_topic_models.dart';

@LazySingleton(as: CatalogCodec)
class CatalogCodecImpl implements CatalogCodec {
  const CatalogCodecImpl();

  @override
  CatalogImport decodeImport(String source) => CatalogImport([
    for (final topic in parseImportTopics(source))
      CatalogImportTopic(
        title: topic.title,
        description: topic.description,
        questions: topic.questions,
      ),
  ]);

  @override
  CatalogSnapshot decodeSnapshot(String source) =>
      CatalogSnapshot(parseRestoreTopics(source));

  @override
  String encodeSnapshot(CatalogSnapshot snapshot) =>
      const JsonEncoder.withIndent('  ').convert({
        'version': 1,
        'topics': [
          for (final topic in snapshot.topics) userTopicToDto(topic).toJson(),
        ],
      });
}
