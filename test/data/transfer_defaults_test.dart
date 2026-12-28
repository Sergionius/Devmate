import 'dart:convert';

import 'package:devmate/features/backup/data/datasources/transfer_defaults.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _SavingPicker extends FilePickerPlatform {
  String? fileName;
  Uint8List? bytes;
  String? mimeType;
  Uri? result;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    this.fileName = fileName;
    this.bytes = bytes;
    this.mimeType = mimeType;
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final originalPicker = FilePickerPlatform.instance;
  late _SavingPicker picker;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    picker = _SavingPicker();
    FilePickerPlatform.instance = picker;
  });

  tearDown(() {
    FilePickerPlatform.instance = originalPicker;
    debugDefaultTargetPlatformOverride = null;
  });

  test('Windows exports UTF-8 JSON with Save As', () async {
    picker.result = Uri.file('C:/backups/devmate.json');

    await defaultShareJsonFile('devmate.json', '{"title":"Привет"}');

    expect(picker.fileName, 'devmate.json');
    expect(picker.mimeType, 'application/json');
    expect(picker.bytes, utf8.encode('{"title":"Привет"}'));
  });

  test('cancelling Windows Save As is not an error', () async {
    await defaultShareJsonFile('devmate.json', '{}');

    expect(picker.fileName, 'devmate.json');
    expect(picker.bytes, isNotNull);
  });
}
