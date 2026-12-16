import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _checker = 'tools/check_architecture.dart';

void main() {
  test('production dependency graph satisfies architecture rules', () async {
    final result = await _run(Directory.current.path);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test('generated implementation files are excluded', () async {
    final root = await _fixture();
    try {
      await _put(
        root,
        'lib/features/a/domain/entities/generated.g.dart',
        "import '../../data/implementation.dart';\n",
      );
      final result = await _run(root.path);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    } finally {
      await root.delete(recursive: true);
    }
  });

  test(
    'representative boundary violations are reported with source locations',
    () async {
      final root = await _fixture();
      try {
        final fixtures = <String, String>{
          'lib/features/a/domain/a.dart':
              "import 'package:shared_preferences/shared_preferences.dart';\n",
          'lib/features/a/domain/data_boundary.dart':
              "import '../data/repositories/a.dart';\n",
          'lib/features/a/domain/dart_convert.dart': "import 'dart:convert';\n",
          'lib/features/a/domain/flutter_core.dart':
              "import '../../../core/design_system/tokens.dart';\n",
          'lib/features/a/domain/barrel.dart':
              "export '../data/repositories/a.dart';\n",
          'lib/core/design_system/tokens.dart':
              "import 'package:flutter/material.dart';\n",
          'lib/features/a/presentation/screens/data.dart':
              "import '../../data/repositories/a.dart';\n",
          'lib/features/a/data/repositories/presentation.dart':
              "import '../../presentation/screens/data.dart';\n",
          'lib/features/a/presentation/screens/cross.dart':
              "import 'package:devmate/features/b/data/repositories/b.dart';\n",
          'lib/features/a/presentation/screens/conditional.dart': "import 'missing.dart' if (dart.library.io) '../../data/repositories/a.dart';\nexport '../../data/repositories/a.dart';\n",
          'lib/core/a.dart': "import '../features/a/domain/entities/a.dart';\n",
          'lib/features/a/domain/a_cycle.dart':
              "import 'package:devmate/features/b/domain/b_cycle.dart';\n",
          'lib/features/b/domain/b_cycle.dart':
              "import 'package:devmate/features/a/domain/a_cycle.dart';\n",
          'lib/features/a/presentation/cubit/get_it.dart':
              "import 'package:get_it/get_it.dart';\n",
          'lib/features/a/presentation/screens/manual.dart':
              'final cubit = AFeatureCubit();\n',
          'lib/features/a/presentation/screens/typed_repository.dart': 'class AScreen { AScreen({required ChatRepository chatRepository}); }\n',
          'lib/features/a/presentation/screens/this_repository.dart':
              'class AScreen { AScreen(this.chatRepository); }\n',
          'lib/features/a/presentation/screens/super_repository.dart':
              'class AScreen { AScreen({super.chatRepository}); }\n',
          'lib/features/a/presentation/cubit/repository.dart':
              'final ARepository repository;\n',
          'lib/features/a/presentation/cubit/repository_getter.dart': 'ARepository get repository => _repository; Object get repo => _repository;\n',
          'lib/features/a/presentation/cubit/other_cubit.dart':
              'class ACubit { ACubit(OtherCubit other); }\n',
          'lib/features/a/presentation/cubit/service_locator.dart':
              'void resolve() { getIt.get<Object>(); }\n',
        };
        for (final entry in fixtures.entries) {
          await _put(root, entry.key, entry.value);
        }
        final result = await _run(root.path);
        final output = '${result.stdout}\n${result.stderr}';
        expect(result.exitCode, isNot(0));
        for (final expected in <String>[
          'Domain may not depend',
          'Presentation may not import concrete Data',
          'Data may not import Presentation',
          'cross-feature imports must target public Domain',
          'Core may not depend',
          'feature dependency cycle',
          'GetIt imports are restricted',
          'must not construct Cubits manually',
          'must not receive repositories to construct Cubits',
          'must not expose repositories publicly',
          'must not depend directly on another Cubit',
          'service locator access is restricted',
        ]) {
          expect(
            output,
            contains(expected),
            reason: 'Missing diagnostic: $expected',
          );
        }
        expect(output, contains('lib/'));
        expect(output, contains(':1 ->'));
        for (final source in <String>[
          'typed_repository.dart',
          'this_repository.dart',
          'super_repository.dart',
          'repository.dart',
          'repository_getter.dart',
        ]) {
          expect(output, contains('lib/features/a/presentation/'));
          expect(output, contains(source));
        }
      } finally {
        await root.delete(recursive: true);
      }
    },
  );
}

Future<Directory> _fixture() async =>
    Directory.systemTemp.createTemp('devmate-architecture-');

Future<void> _put(Directory root, String path, String content) async {
  final file = File('${root.path}/$path');
  await file.parent.create(recursive: true);
  await file.writeAsString(content);
}

Future<ProcessResult> _run(String root) => Process.run('dart', [
  'run',
  _checker,
  root,
], workingDirectory: Directory.current.path);
