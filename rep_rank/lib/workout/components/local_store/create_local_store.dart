import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

Future<Database> initializeDatabase({String? databasePath}) async {
  final path = databasePath ?? join(await getDatabasesPath(), 'reprank.db');

  return await openDatabase(
    path,
    version: 1,
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE workout_sessions (
            session_id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            start_time TEXT NOT NULL,
            end_time TEXT,
            updated_at TEXT NOT NULL,
            deleted_at TEXT
        );
      ''');
      await db.execute('''
        CREATE TABLE exercise_log (
            exercise_log_id TEXT PRIMARY KEY,
            session_id TEXT NOT NULL,
            exercise_id TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            deleted_at TEXT,
            is_pending INTEGER NOT NULL DEFAULT 1
        );
      ''');
      await db.execute('''
        CREATE TABLE set_log (
            set_log_id TEXT PRIMARY KEY,
            exercise_log_id TEXT NOT NULL,
            weight REAL NOT NULL DEFAULT 0,
            repetitions INTEGER NOT NULL DEFAULT 0,
            deleted_at TEXT
        );
      ''');
    },
  );
}
