import '../../../components/auth/account_scope.dart';
import 'account_local_stores.dart';
import 'create_local_store.dart';

/// Opens SQLite for the active account and registers sign-out cleanup.
/// Register this before registering sync cleanup so sync stops first.
Future<AccountLocalStores> openScopedLocalStores(
  AccountScope scope, {
  String? directoryPath,
}) async {
  if (!scope.isActive) {
    throw StateError('Cannot open storage for a closed account.');
  }

  final stores = await AccountLocalStores.open(
    userId: scope.account.id,
    directoryPath: directoryPath,
  );

  try {
    scope.onClose(stores.close);
    return stores;
  } catch (_) {
    await stores.close();
    rethrow;
  }
}

/// Supply this callback to the account deletion controller.
/// It must run only after account deletion is confirmed
/// and active database connections have been closed.
Future<void> purgeClosedAccountFiles(String accountId) =>
    deleteAccountDatabase(userId: accountId);
