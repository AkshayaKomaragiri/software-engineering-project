// Author: Anshika
//
// Tests for the QR-03 complexity gate (tool/complexity.dart). The expected
// values come from the McCabe definition in QR-03: 1 + one per decision.

import 'package:flutter_test/flutter_test.dart';

import '../../tool/complexity.dart';

int complexityOf(String source, String name) =>
    measureSource(source).firstWhere((m) => m.name == name).complexity;

void main() {
  test('T-CI-01 QR-03 a function with no decisions scores 1', () {
    expect(complexityOf('int f() => 1;', 'f'), 1);
  });

  test('T-CI-02 QR-03 if, else-if, loops and catch each add 1', () {
    const source = '''
void f(int a, List<int> xs) {
  if (a > 0) {
  } else if (a < 0) {
  }
  for (final x in xs) {}
  while (a > 5) { a--; }
  try {} catch (e) {}
}
''';
    expect(complexityOf(source, 'f'), 6);
  });

  test('T-CI-03 QR-03 &&, ||, ?? and ?: each add 1', () {
    const source = '''
bool f(bool a, bool b, int? c) => (a && b) || (c ?? 0) > 1 ? true : false;
''';
    expect(complexityOf(source, 'f'), 5);
  });

  test('T-CI-04 QR-03 switch cases add 1 each; the default does not', () {
    const source = '''
String f(int a) {
  switch (a) {
    case 1: return 'one';
    case 2: return 'two';
    default: return 'many';
  }
}
String g(int a) => switch (a) { 1 => 'one', 2 => 'two', _ => 'many' };
''';
    expect(complexityOf(source, 'f'), 3);
    expect(complexityOf(source, 'g'), 3);
  });

  test('T-CI-05 QR-03 methods are measured and closures are separate', () {
    const source = '''
class A {
  void m(List<int> xs) {
    if (xs.isEmpty) return;
    xs.where((x) => x > 0 && x < 9);
  }
}
''';
    final results = measureSource(source);
    expect(results.firstWhere((r) => r.name == 'm').complexity, 2);
    expect(results.firstWhere((r) => r.name == 'closure').complexity, 2);
  });

  test('T-CI-06 QR-03 a function with 10 decisions scores 11, over the limit',
      () {
    final ifs = List.generate(10, (i) => '  if (a == $i) return $i;').join('\n');
    final source = 'int f(int a) {\n$ifs\n  return -1;\n}';
    expect(complexityOf(source, 'f'), 11);
  });

  test('T-CI-07 QR-03 decisions written in comments or strings do not count',
      () {
    const source = '''
String f() {
  // if (a) && b || c
  return 'if while for && ||';
}
''';
    expect(complexityOf(source, 'f'), 1);
  });
}
