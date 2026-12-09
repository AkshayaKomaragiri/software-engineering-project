# Default Flutter oracle audit

Tested application commit: `1fa3336268ec856d50d225f7cee70255c52936c1`. Population: 113 cases that ran in the default Flutter suite. The opt-in provider placeholder and the provider tests run separately were excluded.

Parsed the candidate's Dart test sources with the analyzer AST. Found 111 statically declared default test callbacks. Two loops in test/widget_test.dart (lines 190 and 267) each register their callback twice, giving 113 executed cases. Compared the expanded Windows run total and inspected the expectation matchers. Every default callback contains an explicit behavioral assertion. No case has zero assertions, and no case asserts only successful completion or absence of an exception. Expected-failure assertions count as behavioral checks. These are source audit counts. Mutation testing was not performed.

| Test file | Static callbacks with behavioral assertions |
| --- | ---: |
| `test/account_deletion_test.dart` | 13 |
| `test/auth_gateway_test.dart` | 12 |
| `test/exercise_progress_test.dart` | 2 |
| `test/goals/weekly_goal_service_test.dart` | 6 |
| `test/local_store/account_database_test.dart` | 2 |
| `test/local_store/account_local_stores_test.dart` | 2 |
| `test/local_store/account_scope_storage_test.dart` | 1 |
| `test/local_store/workout_records_test.dart` | 6 |
| `test/logging/workout_logging_service_test.dart` | 11 |
| `test/privacy_receipts_test.dart` | 3 |
| `test/production_ui_test.dart` | 6 |
| `test/startup_test.dart` | 1 |
| `test/supabase_dotenv_test.dart` | 5 |
| `test/sync/sync_service_test.dart` | 13 |
| `test/tool/complexity_test.dart` | 7 |
| `test/widget_test.dart` | 15 |
| `test/workout_integration_test.dart` | 3 |
| `test/workout_services_test.dart` | 3 |
