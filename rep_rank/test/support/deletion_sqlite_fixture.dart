import 'dart:async';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

/// SQLite resources and a simulated in-flight upload for offline tests only.
class DeletionSqliteFixture {
  DeletionSqliteFixture(this.directory);
  final Directory directory;
  final handles = <String, Database>{};
  final events = <String>[];
  final uploadResult = Completer<void>();
  bool failFirstPurge = true;

  File file(String id) =>
      File([directory.path, '$id.sqlite'].join(Platform.pathSeparator));

  void open(String id) {
    final db = sqlite3.open(file(id).path);
    handles[id] = db;
    db.execute('CREATE TABLE settings (value TEXT NOT NULL)');
    db.execute('INSERT INTO settings VALUES (?)', [id]);
  }

  Future<void> upload(String id, bool Function() active) async {
    await uploadResult.future;
    if (!active()) {
      events.add('stale upload ignored');
      return;
    }
    handles[id]!.execute("UPDATE settings SET value = 'stale'");
  }

  Future<void> close(String id) async {
    handles.remove(id)?.close();
    events.add('close $id');
  }

  Future<void> purge(String id) async {
    if (handles.containsKey(id)) throw StateError('Database still open');
    if (failFirstPurge) {
      failFirstPurge = false;
      throw const FileSystemException('Injected purge failure');
    }
    final target = file(id);
    if (await target.exists()) await target.delete();
    events.add('purge $id');
  }

  String setting(String id) =>
      handles[id]!.select('SELECT value FROM settings').single['value']
          as String;

  void dispose() {
    for (final database in handles.values) {
      database.close();
    }
    handles.clear();
  }
}
