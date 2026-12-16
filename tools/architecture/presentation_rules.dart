import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

/// Type-aware declaration and expression rules. The surrounding checker owns
/// import/conditional-export and feature-graph validation.
void checkPresentationRules(
  String path,
  ResolvedUnitResult result,
  List<String> violations, {
  required bool allowLocator,
}) {
  result.unit.accept(
    _PresentationVisitor(path, result, violations, allowLocator),
  );
}

class _PresentationVisitor extends RecursiveAstVisitor<void> {
  _PresentationVisitor(
    this.path,
    this.result,
    this.violations,
    this.allowLocator,
  );

  final String path;
  final ResolvedUnitResult result;
  final List<String> violations;
  final bool allowLocator;
  bool get isCubit => path.contains('/cubit/') || path.contains('/cubits/');
  bool get isScreen =>
      path.contains('/screens/') ||
      path.contains('/widgets/') ||
      path.endsWith('_screen.dart') ||
      path.endsWith('_widget.dart');

  void report(AstNode node, String message) => violations.add(
    '$path:${result.lineInfo.getLocation(node.offset).lineNumber} -> $node: $message',
  );

  bool isCapability(DartType? type) =>
      _isCapability(type, <InterfaceElement>{});

  bool _isCapability(DartType? type, Set<InterfaceElement> seen) {
    if (type is! InterfaceType || !seen.add(type.element)) return false;
    final uri = type.element.library.uri.toString();
    final name = type.element.name ?? '';
    final isPort =
        name.endsWith('Repository') ||
        name.endsWith('Reader') ||
        name.endsWith('Editor') ||
        name.endsWith('Transfer') ||
        name.endsWith('Recorder') ||
        name.endsWith('Resetter') ||
        name.endsWith('Access');
    return (uri.contains('/domain/repositories/') && isPort) ||
        type.typeArguments.any((argument) => _isCapability(argument, seen)) ||
        type.allSupertypes.any((supertype) => _isCapability(supertype, seen));
  }

  bool isCubitType(DartType? type) {
    if (type is! InterfaceType) return false;
    if (type.element.name == 'Cubit' &&
        type.element.library.uri.toString().startsWith('package:bloc/')) {
      return true;
    }
    return type.allSupertypes.any(
      (supertype) =>
          supertype.element.name == 'Cubit' &&
          supertype.element.library.uri.toString().startsWith('package:bloc/'),
    );
  }

  void checkMember(AstNode node, DartType? type, {required bool public}) {
    if (isCubit && isCubitType(type)) {
      report(node, 'Cubits must not depend directly on another Cubit');
    }
    if (isCubit && public && isCapability(type)) {
      report(node, 'Cubits must not expose repositories publicly');
    }
    if (isScreen && isCapability(type)) {
      if (node is FormalParameter) {
        report(
          node,
          'screens/widgets must not receive repositories to construct Cubits',
        );
      } else if (node is VariableDeclaration) {
        report(node, 'screens/widgets must not access repositories directly');
      }
    }
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    for (final variable in node.fields.variables) {
      final name = variable.name.lexeme;
      checkMember(
        variable,
        variable.declaredFragment?.element.type,
        public: !name.startsWith('_'),
      );
    }
    super.visitFieldDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (isCubit && node.parameters != null) {
      for (final parameter in node.parameters!.parameters) {
        checkMember(
          parameter,
          parameter.declaredFragment?.element.type,
          public: false,
        );
      }
    }
    if (node.isGetter || isCubit) {
      final inferred = switch (node.body) {
        ExpressionFunctionBody(:final expression) => expression.staticType,
        _ => null,
      };
      final declared = node.declaredFragment?.element.returnType;
      checkMember(
        node,
        declared is DynamicType ? inferred : declared ?? inferred,
        public: !node.name.lexeme.startsWith('_'),
      );
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    if (isCubit || isScreen) {
      for (final parameter in node.parameters.parameters) {
        checkMember(
          parameter,
          parameter.declaredFragment?.element.type,
          public: false,
        );
      }
    }
    super.visitConstructorDeclaration(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (isScreen && isCubitType(node.staticType)) {
      report(
        node,
        'screens/widgets must not construct Cubits manually; use BlocProvider',
      );
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final methodUri = node.methodName.element?.library?.uri.toString() ?? '';
    if (isScreen &&
        (methodUri.startsWith('package:provider/') ||
            methodUri.startsWith('package:flutter_bloc/')) &&
        (node.typeArguments?.arguments.any(
                  (argument) => isCapability(argument.type),
                ) ==
                true ||
            isCapability(node.staticType))) {
      report(node, 'screens/widgets must not access repositories directly');
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (!allowLocator && element != null) {
      final uri = element.library?.uri.toString();
      if ((element is InterfaceElement &&
              element.name == 'GetIt' &&
              uri == 'package:get_it/get_it.dart') ||
          (node.name == 'getIt' &&
              uri?.endsWith('/app/di/injection.dart') == true)) {
        report(
          node,
          'service locator access is restricted to application composition',
        );
      }
    }
    super.visitSimpleIdentifier(node);
  }
}
