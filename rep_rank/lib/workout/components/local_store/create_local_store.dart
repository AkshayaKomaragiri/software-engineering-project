import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

DatabaseFactory get _factory {
  if (!Platform.isAndroid && !Platform.isIOS && !Platform.isMacOS) {
    sqfliteFfiInit();
    return databaseFactoryFfi;
  }
  return databaseFactory;
}

Future<String> accountDatabasePath({
  required String userId,
  String? directoryPath,
}) async {
  if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(userId)) {
    throw ArgumentError.value(userId, 'userId', 'Invalid account ID');
  }

  final directory =
      directoryPath ??
      (Platform.isAndroid || Platform.isIOS
          ? await getDatabasesPath()
          : (await getApplicationSupportDirectory()).path);

  await Directory(directory).create(recursive: true);

  return p.join(directory, 'rep_rank_$userId.db');
}

Future<Database> initializeDatabase({
  required String userId,
  String? directoryPath,
}) async {
  final path = await accountDatabasePath(
    userId: userId,
    directoryPath: directoryPath,
  );

  return _factory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE workout_sessions (
            session_id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            start_time TEXT NOT NULL,
            end_time TEXT,
            updated_at TEXT NOT NULL,
            deleted_at TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE exercise_log (
            exercise_log_id TEXT PRIMARY KEY,
            session_id TEXT NOT NULL,
            exercise_id TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            deleted_at TEXT,
            is_pending INTEGER NOT NULL DEFAULT 1,
            FOREIGN KEY (session_id)
              REFERENCES workout_sessions(session_id)
              ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE set_log (
            set_log_id TEXT PRIMARY KEY,
            exercise_log_id TEXT NOT NULL,
            weight REAL NOT NULL DEFAULT 0,
            repetitions INTEGER NOT NULL DEFAULT 0,
            deleted_at TEXT,
            FOREIGN KEY (exercise_log_id)
              REFERENCES exercise_log(exercise_log_id)
              ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE INDEX idx_local_sessions_user
          ON workout_sessions(user_id)
        ''');

        await db.execute('''
          CREATE INDEX idx_local_logs_session
          ON exercise_log(session_id)
        ''');

        await db.execute('''
          CREATE INDEX idx_local_logs_pending
          ON exercise_log(is_pending)
        ''');
      },
    ),
  );
}

/// Call this during sign-out, before switching accounts.
Future<void> closeLocalDatabase(Database db) async {
  if (db.isOpen) {
    await db.close();
  }
}

/// Only call after confirmed account deletion.
/// Close any open database connection first.
Future<void> deleteAccountDatabase({
  required String userId,
  String? directoryPath,
}) async {
  final path = await accountDatabasePath(
    userId: userId,
    directoryPath: directoryPath,
  );

  await _factory.deleteDatabase(path);
}
