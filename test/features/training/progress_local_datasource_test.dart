import 'dart:convert';

import 'package:devmate/features/training/data/datasources/progress_local_datasource.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'reads the devmate.progress.v1 document written by previous versions',
    () async {
      // A document exactly as the pre-migration `LocalProgressRepository`
      // persisted it: a JSON object of question id to 5|10, including values
      // a newer app would never write.
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'devmate.progress.v1': jsonEncode({
              'fe-1': 10,
              'fe-2': 5,
              'weird': 7,
              'string': '5',
            }),
          });

      final scores = await LocalProgressDatasource().load();

      expect(scores, {'fe-1': 10, 'fe-2': 5});
    },
  );

  test('saves scores under the same key and shape', () async {
    SharedPreferences.setMockInitialValues({});
    final datasource = LocalProgressDatasource();

    await datasource.save({'fe-1': 5});

    final raw = await SharedPreferencesAsync().getString('devmate.progress.v1');
    expect(jsonDecode(raw!), {'fe-1': 5});
  });

  test('undecodable documents fall back to empty progress', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'devmate.progress.v1': '{not json',
        });

    expect(await LocalProgressDatasource().load(), isEmpty);
  });
}
