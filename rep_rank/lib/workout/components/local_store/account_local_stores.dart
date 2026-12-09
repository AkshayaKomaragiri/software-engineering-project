import 'package:sqflite/sqflite.dart';

import '../sync/sqlite_sync_local_store.dart';
import 'create_local_store.dart';
import 'workout_records.dart';
import 'sqlite_workout_store.dart';

/// SQLite resources owned by one signed-in account.
class AccountLocalStores {
  AccountLocalStores._(this.userId, this._database, this._directoryPath);

  final String userId;
  final Database _database;
  final String? _directoryPath;

  late final SqliteWorkoutRecords workoutRecords = SqliteWorkoutRecords(
    _database,
    userId: userId,
  );

  late final SqliteSyncLocalStore syncLocalStore = SqliteSyncLocalStore(
    _database,
    userId: userId,
  );

  late final store = SqliteWorkoutStore(workoutRecords, syncLocalStore);

  static Future<AccountLocalStores> open({
    required String userId,
    String? directoryPath,
  }) async {
    final db = await initializeDatabase(
      userId: userId,
      directoryPath: directoryPath,
    );

    return AccountLocalStores._(userId, db, directoryPath);
  }

  bool get isOpen => _database.isOpen;

  /// Call on sign-out. Saved data remains on this device.
  Future<void> close() => closeLocalDatabase(_database);

  /// Call only after confirmed account deletion.
  Future<void> deleteLocalData() async {
    await close();
    await deleteAccountDatabase(userId: userId, directoryPath: _directoryPath);
  }
}
