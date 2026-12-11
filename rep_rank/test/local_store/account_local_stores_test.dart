import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;
import 'package:sqflite/sqflite.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/workout/components/local_store/account_local_stores.dart';
import 'package:rep_rank/workout/components/local_store/create_local_store.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('T-STORE-09 CON-02: account resources close on sign-out', () async {
    final dir = await Directory.systemTemp.createTemp('account_scope_');

    try {
      final stores = await AccountLocalStores.open(
        userId: 'user-a',
        directoryPath: dir.path,
      );

      expect(stores.isOpen, isTrue);
      await stores.close();
      expect(stores.isOpen, isFalse);

      final reopened = await AccountLocalStores.open(
        userId: 'user-a',
        directoryPath: dir.path,
      );
      expect(reopened.isOpen, isTrue);
      await reopened.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test(
    'T-STORE-10 CON-02: confirmed deletion removes local database',
    () async {
      final dir = await Directory.systemTemp.createTemp('account_delete_');

      try {
        final stores = await AccountLocalStores.open(
          userId: 'user-a',
          directoryPath: dir.path,
        );

        final path = await accountDatabasePath(
          userId: 'user-a',
          directoryPath: dir.path,
        );

        expect(await File(path).exists(), isTrue);

        await stores.deleteLocalData();

        expect(stores.isOpen, isFalse);
        expect(await File(path).exists(), isFalse);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
}
