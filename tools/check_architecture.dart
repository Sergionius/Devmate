import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

void main(List<String> arguments) {
  final root = arguments.isEmpty ? Directory.current.path : arguments.single;
  final sourceRoot = Directory('$root/lib');
  if (!sourceRoot.existsSync()) {
    stderr.writeln('No lib directory at $root');
    exitCode = 2;
    return;
  }
  final files =
      sourceRoot
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (file) => file.path.endsWith('.dart') && !_generated(file.path),
          )
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final violations = <String>[];
  final featureEdges = <String, Set<String>>{};
  final flutterDependentCore = _flutterDependentCoreFiles(files, root);
  const locatorBoundaries = <String>{
    'lib/app/bootstrap.dart',
    'lib/app/di/injection.dart',
    'lib/app/router.dart',
  };

  for (final file in files) {
    final path = _relative(file.path, root);
    final content = file.readAsStringSync();
    final unit = parseString(content: content, path: file.path).unit;
    final sourceFeature = _feature(path);
    final sourceLayer = _layer(path);

    for (final directive in unit.directives.whereType<UriBasedDirective>()) {
      final uris = _directiveUris(directive);
      for (final uri in uris.whereType<String>()) {
        final target = _resolve(path, uri, root);
        final package = _package(uri);
        final targetLayer = target == null ? null : _layer(target);
        final targetFeature = target == null ? null : _feature(target);
        final line = content.substring(0, directive.offset).split('\n').length;
        void reject(String message) =>
            violations.add('$path:$line -> ${target ?? uri}: $message');

        if (sourceLayer == 'domain' &&
            ((_forbiddenDomainPackage(package)) ||
                targetLayer == 'data' ||
                targetLayer == 'presentation' ||
                target?.startsWith('lib/app/') == true ||
                targetLayer == 'flutter_core' ||
                (target != null && flutterDependentCore.contains(target)) ||
                uri == 'dart:convert')) {
          reject(
            'Domain may not depend on Flutter, infrastructure, composition, Data, or Presentation',
          );
        }
        if (sourceLayer == 'presentation' && targetLayer == 'data') {
          reject('Presentation may not import concrete Data implementations');
        }
        if (sourceLayer == 'data' && targetLayer == 'presentation') {
          reject('Data may not import Presentation');
        }
        if (sourceLayer == 'core' && targetFeature != null) {
          reject('Core may not depend on feature implementations');
        }
        if (sourceFeature != null &&
            targetFeature != null &&
            sourceFeature != targetFeature) {
          if (targetLayer != 'domain' || target!.contains('/domain/src/')) {
            reject('cross-feature imports must target public Domain contracts');
          }
          featureEdges
              .putIfAbsent(sourceFeature, () => <String>{})
              .add(targetFeature);
        }
        if (package == 'get_it' && !locatorBoundaries.contains(path)) {
          reject('GetIt imports are restricted to application composition');
        }
      }
    }

    final locatorReference = RegExp(r'\bGetIt\b|\bgetIt\b').firstMatch(content);
    if (locatorReference != null && !locatorBoundaries.contains(path)) {
      final index = locatorReference.start;
      violations.add(
        '$path:${content.substring(0, index).split('\n').length}: service locator access is restricted to application composition',
      );
    }
    _checkPresentationPatterns(path, content, violations);
  }

  for (final feature in featureEdges.keys.toList()..sort()) {
    final path = <String>[];
    final visiting = <String>{};
    bool visit(String node) {
      if (node == feature && path.isNotEmpty) {
        path.add(node);
        return true;
      }
      if (!visiting.add(node)) return false;
      path.add(node);
      for (final next in (featureEdges[node] ?? <String>{}).toList()..sort()) {
        if (visit(next)) return true;
      }
      path.removeLast();
      return false;
    }

    if ((featureEdges[feature] ?? <String>{}).any(visit)) {
      violations.add(
        'lib/features/$feature: feature dependency cycle: ${path.join(' -> ')}',
      );
    }
  }

  if (violations.isEmpty) {
    stdout.writeln(
      'Architecture boundaries verified (${files.length} Dart files).',
    );
  } else {
    for (final violation in violations.toSet().toList()..sort()) {
      stderr.writeln(violation);
    }
    exitCode = 1;
  }
}

void _checkPresentationPatterns(
  String path,
  String content,
  List<String> violations,
) {
  if (_layer(path) != 'presentation') return;
  final isCubit = path.contains('/cubit/') || path.contains('/cubits/');
  final isScreenOrWidget =
      path.contains('/screens/') ||
      path.contains('/widgets/') ||
      path.endsWith('_screen.dart') ||
      path.endsWith('_widget.dart');

  if (isCubit) {
    final publicRepo = RegExp(
      r'\b(?:final|late\s+final)\s+\w*[Rr]epository\s+(\w+)\s*;|\b\w*[Rr]epository\s+get\s+(\w+)|\bget\s+([A-Za-z_]\w*)',
    );
    for (final match in publicRepo.allMatches(content)) {
      final name = match.group(1) ?? match.group(2) ?? match.group(3)!;
      if (!name.startsWith('_') &&
          RegExp(
            r'(?:Repository|Repo)$',
            caseSensitive: false,
          ).hasMatch(name)) {
        violations.add(
          '$path:${content.substring(0, match.start).split('\n').length}: Cubits must not expose repositories publicly',
        );
      }
    }
    final crossCubit = RegExp(r'\b(?:final\s+)?\w*Cubit\s+\w+\s*(?:[,;)])');
    for (final match in crossCubit.allMatches(content)) {
      final lineStart = content.lastIndexOf('\n', match.start) + 1;
      final lineEnd = content.indexOf('\n', match.end);
      final line = content.substring(
        lineStart,
        lineEnd < 0 ? content.length : lineEnd,
      );
      if (RegExp(r'\bdispose\w*Cubit\s*\(').hasMatch(line)) continue;
      violations.add(
        '$path:${content.substring(0, match.start).split('\n').length}: Cubits must not depend directly on another Cubit',
      );
    }
  }
  if (isScreenOrWidget) {
    final manualCreation = RegExp(r'\b[A-Z]\w*Cubit\s*\(');
    for (final match in manualCreation.allMatches(content)) {
      violations.add(
        '$path:${content.substring(0, match.start).split('\n').length}: screens/widgets must not construct Cubits manually; use BlocProvider',
      );
    }
    final repoConstructor = RegExp(
      r'\b(?:required\s+)?(?:\w*[Rr]epository\s+\w+|(?:this|super)\.\w*(?:[Rr]epository|[Rr]epo))\s*[,})]',
    );
    for (final match in repoConstructor.allMatches(content)) {
      violations.add(
        '$path:${content.substring(0, match.start).split('\n').length}: screens/widgets must not receive repositories to construct Cubits',
      );
    }
  }
}

Set<String> _flutterDependentCoreFiles(List<File> files, String root) {
  final imports = <String, Set<String>>{};
  final flutterDependent = <String>{};
  const flutterPackages = <String>{
    'flutter',
    'flutter_bloc',
    'material_ui',
    'cupertino_ui',
    'go_router',
    'url_launcher',
    'share_plus',
    'file_picker',
    'flutter_secure_storage',
    'shared_preferences',
    'path_provider',
    'sembast_web',
  };

  for (final file in files) {
    final path = _relative(file.path, root);
    if (!path.startsWith('lib/core/')) continue;
    final unit = parseString(
      content: file.readAsStringSync(),
      path: file.path,
    ).unit;
    final dependencies = <String>{};
    for (final directive in unit.directives.whereType<UriBasedDirective>()) {
      for (final uri in _directiveUris(directive).whereType<String>()) {
        final package = _package(uri);
        if (uri == 'dart:ui' ||
            (package != null && flutterPackages.contains(package))) {
          flutterDependent.add(path);
        }
        final target = _resolve(path, uri, root);
        if (target != null && target.startsWith('lib/core/')) {
          dependencies.add(target);
        }
      }
    }
    imports[path] = dependencies;
  }

  var changed = true;
  while (changed) {
    changed = false;
    for (final entry in imports.entries) {
      if (!flutterDependent.contains(entry.key) &&
          entry.value.any(flutterDependent.contains)) {
        flutterDependent.add(entry.key);
        changed = true;
      }
    }
  }
  return flutterDependent;
}

List<String?> _directiveUris(UriBasedDirective directive) {
  final uris = <String?>[directive.uri.stringValue];
  final configurations = switch (directive) {
    ImportDirective() => directive.configurations,
    ExportDirective() => directive.configurations,
    _ => const <Configuration>[],
  };
  uris.addAll(
    configurations.map((configuration) => configuration.uri.stringValue),
  );
  return uris;
}

String _relative(String path, String root) =>
    path.replaceAll('\\', '/').substring(root.replaceAll('\\', '/').length + 1);
String? _feature(String path) =>
    RegExp(r'^lib/features/([^/]+)/').firstMatch(path)?.group(1);
String _layer(String path) {
  if (path.startsWith('lib/core/')) {
    return path.startsWith('lib/core/platform/') ? 'flutter_core' : 'core';
  }
  return RegExp(r'^lib/features/[^/]+/(domain|data|presentation)/')
          .firstMatch(path)
          ?.group(1) ??
      'other';
}

bool _generated(String path) =>
    path.endsWith('.g.dart') ||
    path.endsWith('.freezed.dart') ||
    path.endsWith('.config.dart') ||
    path.endsWith('.mocks.dart');
String? _package(String uri) =>
    uri.startsWith('package:') ? uri.substring(8).split('/').first : null;
bool _forbiddenDomainPackage(String? name) =>
    name != null &&
    RegExp(
      r'^(flutter|flutter_bloc|bloc|get_it|injectable|shared_preferences|shared_preferences_platform_interface|flutter_secure_storage|sembast|sembast_web|http|http_parser|dio|json_annotation|json_serializable|freezed_annotation|path_provider|file_picker|openai_dart|sqflite|hive|url_launcher|share_plus|cross_file|built_value|protobuf|xml)$',
    ).hasMatch(name);

String? _resolve(String source, String uri, String root) {
  if (uri.startsWith('dart:')) return null;
  String? target;
  if (uri.startsWith('package:devmate/')) {
    target = 'lib/${uri.substring('package:devmate/'.length)}';
  } else if (uri.startsWith('package:')) {
    return null;
  } else if (!uri.startsWith('/')) {
    final segments = <String>[];
    for (final segment
        in '${File('$root/$source').parent.path}/$uri'
            .replaceAll('\\', '/')
            .split('/')) {
      if (segment == '..') {
        if (segments.isNotEmpty) segments.removeLast();
      } else if (segment != '.' && segment.isNotEmpty) {
        segments.add(segment);
      }
    }
    final absolute = '/${segments.join('/')}';
    final normalizedRoot = root.replaceAll('\\', '/');
    if (!absolute.startsWith('$normalizedRoot/')) return null;
    target = absolute.substring(normalizedRoot.length + 1);
  }
  if (target == null) return null;
  final candidate = File('$root/$target');
  if (candidate.existsSync()) return target;
  // Resolve extensionless relative imports against Dart's default .dart extension.
  return File('$root/$target.dart').existsSync() ? '$target.dart' : target;
}
