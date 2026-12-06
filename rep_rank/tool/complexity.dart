// Author: Anshika
//
// QR-03 / QAS-03 gate: fails if any function or method has a cyclomatic
// complexity above the limit (default 10).
//
//   dart run tool/complexity.dart            # checks lib/, limit 10
//   dart run tool/complexity.dart --max 10 lib test
//
// Cyclomatic complexity = 1 + the number of decision points in a function.
// Decision points counted (McCabe, as most Dart metric tools count them):
//   if / else-if, collection-if, for, for-in, collection-for, while, do,
//   each switch case except the default / `_` case, catch, ?:, &&, ||, ??
// A closure is measured on its own, not added to the function around it.
// The code is parsed with Dart's own analyzer package, so comments and
// strings can never be miscounted as decisions.

import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

/// One measured function, method, constructor or closure.
class Measurement {
  const Measurement(this.file, this.name, this.line, this.complexity);

  final String file;
  final String name;
  final int line;
  final int complexity;

  @override
  String toString() => '$file:$line  $name  complexity $complexity';
}

/// Measures every function in [source]. Used by the tests and by [main].
List<Measurement> measureSource(String source, {String file = '<source>'}) {
  final result = parseString(
    content: source,
    featureSet: FeatureSet.latestLanguageVersion(),
    throwIfDiagnostics: false,
  );
  final visitor = ComplexityVisitor(file, result.lineInfo);
  result.unit.accept(visitor);
  return visitor.results;
}

class _Counter {
  _Counter(this.name, this.line);
  final String name;
  final int line;
  int complexity = 1;
}

class ComplexityVisitor extends RecursiveAstVisitor<void> {
  ComplexityVisitor(this.file, this.lineInfo);

  final String file;
  final LineInfo lineInfo;
  final results = <Measurement>[];
  final _open = <_Counter>[];

  int _line(AstNode node) => lineInfo.getLocation(node.offset).lineNumber;

  void _measure(String name, AstNode node, void Function() visitChildren) {
    _open.add(_Counter(name, _line(node)));
    visitChildren();
    final done = _open.removeLast();
    results.add(Measurement(file, done.name, done.line, done.complexity));
  }

  void _decision() {
    if (_open.isNotEmpty) _open.last.complexity++;
  }

  // --- Units that get their own score -----------------------------------

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) => _measure(
    node.name.lexeme,
    node,
    () => super.visitFunctionDeclaration(node),
  );

  @override
  void visitMethodDeclaration(MethodDeclaration node) => _measure(
    node.name.lexeme,
    node,
    () => super.visitMethodDeclaration(node),
  );

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) => _measure(
    node.name?.lexeme ?? 'constructor',
    node,
    () => super.visitConstructorDeclaration(node),
  );

  @override
  void visitFunctionExpression(FunctionExpression node) {
    if (node.parent is FunctionDeclaration) {
      super.visitFunctionExpression(node); // already measured as a function
      return;
    }
    _measure('closure', node, () => super.visitFunctionExpression(node));
  }

  // --- Decision points ---------------------------------------------------

  @override
  void visitIfStatement(IfStatement node) {
    _decision();
    super.visitIfStatement(node);
  }

  @override
  void visitIfElement(IfElement node) {
    _decision();
    super.visitIfElement(node);
  }

  @override
  void visitForStatement(ForStatement node) {
    _decision();
    super.visitForStatement(node);
  }

  @override
  void visitForElement(ForElement node) {
    _decision();
    super.visitForElement(node);
  }

  @override
  void visitWhileStatement(WhileStatement node) {
    _decision();
    super.visitWhileStatement(node);
  }

  @override
  void visitDoStatement(DoStatement node) {
    _decision();
    super.visitDoStatement(node);
  }

  @override
  void visitSwitchCase(SwitchCase node) {
    _decision();
    super.visitSwitchCase(node);
  }

  @override
  void visitSwitchPatternCase(SwitchPatternCase node) {
    _decision();
    super.visitSwitchPatternCase(node);
  }

  @override
  void visitSwitchExpressionCase(SwitchExpressionCase node) {
    if (node.guardedPattern.pattern is! WildcardPattern) _decision();
    super.visitSwitchExpressionCase(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    _decision();
    super.visitCatchClause(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    _decision();
    super.visitConditionalExpression(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    const decisions = {'&&', '||', '??'};
    if (decisions.contains(node.operator.lexeme)) _decision();
    super.visitBinaryExpression(node);
  }
}

void main(List<String> args) {
  var max = 10;
  final folders = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--max' && i + 1 < args.length) {
      max = int.parse(args[++i]);
    } else {
      folders.add(args[i]);
    }
  }
  if (folders.isEmpty) folders.add('lib');

  final all = <Measurement>[];
  for (final folder in folders) {
    final files = Directory(folder).absolute
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.endsWith('.g.dart'));
    for (final file in files) {
      final relative = file.path.substring(Directory.current.path.length + 1);
      all.addAll(measureSource(file.readAsStringSync(), file: relative));
    }
  }

  final tooComplex = all.where((m) => m.complexity > max).toList()
    ..sort((a, b) => b.complexity.compareTo(a.complexity));
  final highest = all.fold(0, (top, m) => m.complexity > top ? m.complexity : top);

  stdout.writeln('Checked ${all.length} functions. Highest complexity: $highest. '
      'Limit: $max.');
  if (tooComplex.isEmpty) {
    stdout.writeln('OK: no function is above the limit (QR-03).');
    return;
  }
  stderr.writeln('${tooComplex.length} function(s) above the limit:');
  for (final m in tooComplex) {
    stderr.writeln('  $m');
  }
  exitCode = 1;
}
