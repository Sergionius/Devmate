import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import 'transfer_file_writer.dart';

/// Reads the text of a user-picked `.json` file, or `null` when the user
/// cancels the picker. The platform picker covers the iOS Files app
/// (including iCloud Drive), Android storage access framework, and the
/// browser file input on web.
Future<String?> defaultPickJsonFile() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: ['json'],
  );
  if (file == null) return null;
  return utf8.decode(await file.readAsBytes());
}

/// Saves a JSON document with Save As on Windows. Other platforms use their
/// share sheet: Files on iOS, other apps on Android, and a download on web.
Future<void> defaultShareJsonFile(String fileName, String content) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
    // saveFile writes the bytes itself; null means the user cancelled.
    await FilePicker.saveFile(
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(content)),
      mimeType: 'application/json',
    );
    return;
  }
  final file = await writeJsonShareFile(fileName, content);
  await SharePlus.instance.share(ShareParams(files: [file]));
}
