# CI pipeline and complexity gate (QR-03) — Anshika

Author: Anshika · Workflow: `.github/workflows/rep-rank-ci.yml`

Every pull request that changes `rep_rank/` runs three checks on GitHub. A PR should merge only when all three are green (QAS-03).

| Step | Command (run from `rep_rank/`) | Fails when |
|---|---|---|
| Static analysis | `flutter analyze` | any error, warning or lint |
| Tests | `flutter test --coverage` | any test fails |
| Complexity (QR-03) | `dart run tool/complexity.dart --max 10 lib` | any function in `lib/` scores above 10 |

## How complexity is measured

`tool/complexity.dart` parses every file in `lib/` with Dart's own `analyzer` package, so comments and strings are never miscounted. Each function, method, constructor and closure gets a score of 1 plus one per decision: `if`/`else if`, collection `if`, `for`, `while`, `do`, each switch case except the default, `catch`, `?:`, `&&`, `||` and `??`. Closures are scored on their own. Tests T-CI-01 to T-CI-07 check the counting against hand-worked examples.

P2 named SonarQube or ESLint/Pylint for QR-03. Neither analyzes Dart, so this script replaces them (decision T-6; record it in §3.3).

## Run it on your own machine

```powershell
cd rep_rank
dart run tool/complexity.dart          # prints the highest score and any function over 10
flutter test test/tool                 # tests for the checker itself
```

The coverage report from each CI run is saved as the `coverage` artifact on the run page. §4.5 uses it.
