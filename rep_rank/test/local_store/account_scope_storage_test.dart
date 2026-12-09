import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;
import 'package:sqflite/sqflite.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/components/auth/account_scope.dart';
import 'package:rep_rank/components/auth/auth_gateway.dart';
import 'package:rep_rank/workout/components/local_store/account_scope_storage.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('T-STORE-11 CON-02: account scope closes SQLite', () async {
    final directory = await Directory.systemTemp.createTemp('scope_storage_');

    try {
      final scope = AccountScope(const Account(id: 'test-user'));

      final stores = await openScopedLocalStores(
        scope,
        directoryPath: directory.path,
      );

      expect(stores.isOpen, isTrue);
      await scope.close();
      expect(stores.isOpen, isFalse);

      await expectLater(
        openScopedLocalStores(scope, directoryPath: directory.path),
        throwsStateError,
      );
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
