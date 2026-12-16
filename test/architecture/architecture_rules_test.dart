import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _checker = 'tools/check_architecture.dart';

void main() {
  test(
    'production dependency graph satisfies architecture rules',
    () async {
      final result = await _run(Directory.current.path);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    },
    // Resolving all production libraries in a fresh Dart process competes
    // with parallel coverage workers on CI.
    timeout: const Timeout(Duration(seconds: 90)),
  );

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
    'dependency directions, cycles, and conditional exports are enforced',
    () async {
      final root = await _fixture();
      try {
        final files = <String, String>{
          'lib/features/a/domain/io.dart': "import 'dart:io';\n",
          'lib/features/a/domain/router.dart':
              "import 'package:go_router/go_router.dart';\n",
          'lib/features/a/domain/material.dart':
              "import 'package:material_ui/material_ui.dart';\n",
          'lib/features/a/domain/cupertino.dart':
              "import 'package:cupertino_ui/cupertino_ui.dart';\n",
          'lib/features/a/domain/barrel.dart': "export '../data/store.dart';\n",
          'lib/features/a/domain/core.dart':
              "import '../../../core/ui.dart';\n",
          'lib/core/ui.dart': "import 'package:flutter/widgets.dart';\n",
          'lib/features/a/domain/cycle.dart':
              "import 'package:devmate/features/b/domain/cycle.dart';\n",
          'lib/features/b/domain/cycle.dart':
              "import 'package:devmate/features/a/domain/cycle.dart';\n",
          'lib/features/a/data/store.dart':
              "import '../presentation/screens/screen.dart';\n",
          'lib/features/a/presentation/screens/screen.dart':
              "import '../../data/store.dart';\n",
          'lib/features/a/presentation/screens/conditional.dart': "import '../../domain/cycle.dart' if (dart.library.io) '../../data/store.dart';\n",
          'lib/features/a/presentation/screens/cross.dart':
              "export 'package:devmate/features/b/data/store.dart';\n",
          'lib/features/b/data/store.dart': 'class Store {}\n',
          'lib/core/feature.dart':
              "import '../features/a/domain/cycle.dart';\n",
        };
        for (final entry in files.entries) {
          await _put(root, entry.key, entry.value);
        }
        final output = await _run(root.path);
        expect(output.exitCode, 1);
        final diagnostics = '${output.stdout}\n${output.stderr}';
        for (final text in [
          'lib/features/a/domain/io.dart:1 -> dart:io: Domain may not depend',
          'lib/features/a/domain/router.dart:1 -> package:go_router/go_router.dart: Domain may not depend',
          'lib/features/a/domain/material.dart:1 -> package:material_ui/material_ui.dart: Domain may not depend',
          'lib/features/a/domain/cupertino.dart:1 -> package:cupertino_ui/cupertino_ui.dart: Domain may not depend',
          'feature dependency cycle',
          'Presentation may not import concrete Data',
          'Data may not import Presentation',
          'Core may not depend',
          'cross-feature imports must target public Domain',
        ]) {
          expect(diagnostics, contains(text));
        }
      } finally {
        await root.delete(recursive: true);
      }
    },
  );

  test('resolved types reject forwarding, provider lookup, and Cubit dependencies', () async {
    final root = await _fixture();
    try {
      await _put(
        root,
        'lib/features/a/domain/repositories/capabilities.dart',
        '''
abstract interface class DemoRepository {}
abstract interface class CatalogReader {}
abstract interface class ProgressReader {}
typedef RepoAlias = DemoRepository;
''',
      );
      await _put(root, 'lib/features/a/presentation/cubit/bad_cubit.dart', '''
import 'package:bloc/bloc.dart';
import '../../domain/repositories/capabilities.dart';
class AnotherCubit extends Cubit<int> { AnotherCubit(): super(0); }
class BadCubit extends Cubit<int> {
  BadCubit(this._repo, this.other, this.gateway): super(0);
  final DemoRepository _repo;
  final AnotherCubit other;
  final RepoAlias gateway;
  late final stored = _repo;
  void consume(AnotherCubit peer) {}
  DemoRepository supply() => _repo;
  DemoRepository get data => _repo;
  get inferred => _repo;
  AnotherCubit get another => other;
  ProgressReader get reader => throw UnimplementedError();
}
''');
      await _put(
        root,
        'lib/features/a/presentation/screens/bad_screen.dart',
        '''
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/repositories/capabilities.dart';
import '../cubit/bad_cubit.dart';
class BadScreen extends StatelessWidget {
  const BadScreen(this.access, {super.key});
  final DemoRepository access;
  @override Widget build(BuildContext context) {
    final manual = AnotherCubit();
    final direct = context.read<ProgressReader>();
    final lookup = RepositoryProvider.of<CatalogReader>(context);
    return Text('\$manual \$direct \$lookup');
  }
}
class ChildScreen extends BadScreen {
  const ChildScreen(super.access, {super.key});
}
''',
      );
      await _put(root, 'lib/app/di/injection.dart', '''
import 'package:get_it/get_it.dart';
final GetIt getIt = GetIt.instance;
''');
      await _put(
        root,
        'lib/features/a/presentation/screens/own_locator.dart',
        '''
import 'package:devmate/app/di/injection.dart';
void locate() { getIt.get<Object>(); }
''',
      );
      await _put(root, 'lib/features/a/presentation/screens/locator.dart', '''
import 'package:get_it/get_it.dart';
void locate() { GetIt.instance.get<Object>(); }
''');
      final output = await _run(root.path);
      expect(output.exitCode, 1);
      final diagnostics = '${output.stdout}\n${output.stderr}';
      for (final text in [
        'bad_cubit.dart:',
        'get data => _repo;: Cubits must not expose repositories publicly',
        'get inferred => _repo;: Cubits must not expose repositories publicly',
        'gateway: Cubits must not expose repositories publicly',
        'stored = _repo: Cubits must not expose repositories publicly',
        'supply() => _repo;: Cubits must not expose repositories publicly',
        'peer: Cubits must not depend directly on another Cubit',
        'get reader => throw UnimplementedError();: Cubits must not expose repositories publicly',
        'other: Cubits must not depend directly on another Cubit',
        'get another => other;: Cubits must not depend directly on another Cubit',
        'bad_screen.dart:',
        'super.access: screens/widgets must not receive repositories to construct Cubits',
        'own_locator.dart:',
        'must not receive repositories to construct Cubits',
        'must not construct Cubits manually',
        'must not access repositories directly',
        'GetIt imports are restricted to application composition',
        'service locator access is restricted to application composition',
      ]) {
        expect(
          diagnostics,
          contains(text),
          reason: 'Missing $text:\n$diagnostics',
        );
      }
      expect(RegExp('bad_screen.dart:[0-9]+ ->').hasMatch(diagnostics), isTrue);
    } finally {
      await root.delete(recursive: true);
    }
  });

  test(
    'valid constructor injection, BlocProvider, modals, and routing pass',
    () async {
      final root = await _fixture();
      try {
        await _put(
          root,
          'lib/features/a/domain/repositories/capabilities.dart',
          '''
import 'dart:collection';
abstract interface class DemoRepository { UnmodifiableListView<int> get values; }
''',
        );
        await _put(
          root,
          'lib/features/a/presentation/cubit/good_cubit.dart',
          '''
import 'package:bloc/bloc.dart';
import '../../domain/repositories/capabilities.dart';
class GoodCubit extends Cubit<int> {
  GoodCubit(this._repository): super(0);
  final DemoRepository _repository;
  void refresh() => emit(_repository.values.length);
}
''',
        );
        await _put(
          root,
          'lib/features/a/presentation/screens/good_screen.dart',
          '''
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/good_cubit.dart';
class GoodScreen extends StatelessWidget {
  const GoodScreen({super.key});
  @override Widget build(BuildContext context) {
    final cubit = context.read<GoodCubit>();
    return GestureDetector(onTap: () => Navigator.pop(context), child: Text('\${cubit.state}'));
  }
}
''',
        );
        await _put(root, 'lib/app/router.dart', '''
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../features/a/presentation/cubit/good_cubit.dart';
import '../features/a/presentation/screens/good_screen.dart';
Widget compose(GoodCubit Function() factory) => BlocProvider(create: (_) => factory(), child: const GoodScreen());
''');
        await _put(root, 'lib/features/a/presentation/screens/words.dart', '''
const text = 'GetIt getIt DemoRepository ForeignCubit()';
// GetIt.instance would be forbidden if used as an expression.
class RepositoryLabel { const RepositoryLabel(); }
class ForeignCubit { const ForeignCubit(); }
const foreign = ForeignCubit();
''');
        final output = await _run(root.path);
        expect(
          output.exitCode,
          0,
          reason: '${output.stdout}\n${output.stderr}',
        );
      } finally {
        await root.delete(recursive: true);
      }
    },
  );

  test('unresolved presentation declarations fail explicitly', () async {
    final root = await _fixture();
    try {
      await _put(
        root,
        'lib/features/a/presentation/screens/broken_screen.dart',
        'class BrokenScreen { MissingDependency get value => throw UnimplementedError(); }\n',
      );
      final output = await _run(root.path);
      expect(output.exitCode, 1);
      expect(output.stderr, contains('semantic resolution failed'));
    } finally {
      await root.delete(recursive: true);
    }
  });
}

Future<Directory> _fixture() async {
  final root = await Directory.systemTemp.createTemp('devmate-architecture-');
  await _put(
    root,
    'pubspec.yaml',
    'name: devmate\nenvironment:\n  sdk: ^3.14.0\n',
  );
  final configuration = jsonDecode(
    await File('.dart_tool/package_config.json').readAsString(),
  ) as Map<String, dynamic>;
  final packages = configuration['packages'] as List<dynamic>;
  final local = packages.cast<Map<String, dynamic>>().singleWhere(
    (package) => package['name'] == 'devmate',
  );
  local['rootUri'] = '../';
  await _put(root, '.dart_tool/package_config.json', jsonEncode(configuration));
  await Directory('${root.path}/lib').create();
  return root;
}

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
