/// Non-secret AI configuration included in a backup.
class BackupAiConfiguration {
  const BackupAiConfiguration({this.baseUrl, this.model});

  final String? baseUrl;
  final String? model;

  bool get isEmpty =>
      (baseUrl == null || baseUrl!.isEmpty) &&
      (model == null || model!.isEmpty);
}
