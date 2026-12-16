import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/error/error.dart';

import 'architecture/presentation_rules.dart';

Future<void> main(List<String> arguments) async {
  final root = Directory(
    arguments.isEmpty ? Directory.current.path : arguments.single,
  ).absolute.path;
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

  final collection = AnalysisContextCollection(
    includedPaths: [sourceRoot.absolute.path],
  );
  try {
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
          final line = content
              .substring(0, directive.offset)
              .split('\n')
              .length;
          void reject(String message) =>
              violations.add('$path:$line -> ${target ?? uri}: $message');

          if (sourceLayer == 'domain' &&
              ((_forbiddenDomainUri(uri)) ||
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
              reject(
                'cross-feature imports must target public Domain contracts',
              );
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

      if (sourceLayer == 'presentation' ||
          (!locatorBoundaries.contains(path) && content.contains('getIt'))) {
        final result = await collection
            .contextFor(file.absolute.path)
            .currentSession
            .getResolvedUnit(file.absolute.path);
        if (result is! ResolvedUnitResult) {
          violations.add('$path:1: semantic resolution failed ($result)');
          continue;
        }
        for (final diagnostic in result.diagnostics.where(
          (diagnostic) =>
              diagnostic.diagnosticCode.severity == DiagnosticSeverity.ERROR,
        )) {
          violations.add(
            '$path:${result.lineInfo.getLocation(diagnostic.offset).lineNumber} -> '
            '${diagnostic.diagnosticCode.lowerCaseName}: semantic resolution failed: '
            '${diagnostic.message}',
          );
        }
        if (result.diagnostics.any(
          (diagnostic) =>
              diagnostic.diagnosticCode.severity == DiagnosticSeverity.ERROR,
        )) {
          continue;
        }
        checkPresentationRules(
          path,
          result,
          violations,
          allowLocator: locatorBoundaries.contains(path),
        );
      }
    }
  } finally {
    await collection.dispose();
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
        if (_forbiddenDomainUri(uri) ||
            (package != null && flutterPackages.contains(package))) {
          flutterDependent.add(path);
        }
        final target = _resolve(path, uri, root);
        if (target?.startsWith('lib/l10n/') == true ||
            target?.startsWith('lib/app/') == true) {
          flutterDependent.add(path);
        }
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
bool _forbiddenDomainUri(String uri) {
  if (uri.startsWith('dart:')) {
    return !const {
      'dart:async',
      'dart:collection',
      'dart:math',
      'dart:core',
    }.contains(uri);
  }
  if (!uri.startsWith('package:')) return false;
  return !const {
    'devmate',
    'meta',
    'collection',
    'equatable',
    'uuid',
  }.contains(_package(uri));
}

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
