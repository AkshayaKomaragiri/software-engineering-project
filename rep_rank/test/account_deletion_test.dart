import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rep_rank/components/auth/account_deletion.dart';
import 'package:rep_rank/components/auth/account_scope.dart';
import 'package:rep_rank/components/auth/auth_gateway.dart';
import 'package:rep_rank/components/auth/auth_gate.dart';
import 'package:rep_rank/components/auth/privacy_acceptance.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rep_rank/components/auth/supabase_auth_gateway.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sdk;

import 'auth_gateway_test.dart' as provider_fixtures;
import 'support/deletion_sqlite_fixture.dart';
import 'widget_test.dart' as auth_fixtures;

const a = Account(id: 'account-a');
const b = Account(id: 'account-b');

class MemoryJournal implements DeletionJournal {
  DeletionIntent? intent;
  bool failWrite = false;
  void Function(DeletionIntent)? onWrite;

  @override
  Future<DeletionIntent?> read() async => intent;
  @override
  Future<void> clear() async => intent = null;
  @override
  Future<void> write(DeletionIntent value) async {
    if (failWrite) throw StateError('fixture write failure');
    onWrite?.call(value);
    intent = value;
  }
}

class DeletionGatewayFake implements AccountDeletionGateway {
  @override
  Account? currentAccount = a;
  final targets = <String>[];
  final receipts = <String>[];
  final cleared = <String>[];
  DeletionResult result = DeletionResult.confirmed;
  bool timeout = false;
  Account reauthenticated = a;

  @override
  Future<DeletionResult> deleteAccount({
    required String accountId,
    required String receipt,
    required String password,
    required String confirmation,
  }) async {
    if (currentAccount?.id != accountId) {
      throw StateError('fixture account changed');
    }
    targets.add(accountId);
    receipts.add(receipt);
    if (timeout) throw TimeoutException('fixture');
    return result;
  }

  @override
  Future<void> restoreDeletionSession(
    String accountId,
    String email,
    String password,
  ) async {
    if (reauthenticated.id != accountId) {
      throw const AuthFailure(AuthProblem.rejected);
    }
    currentAccount = reauthenticated;
  }

  @override
  Future<void> clearDeletedSession(String accountId) async {
    cleared.add(accountId);
    if (currentAccount?.id == accountId) currentAccount = null;
  }
}

class MemoryPreferences extends Fake implements SharedPreferencesAsync {
  final values = <String, bool>{};
  @override
  Future<bool?> getBool(String key) async => values[key];
  @override
  Future<void> setBool(String key, bool value) async => values[key] = value;
  @override
  Future<Set<String>> getKeys({Set<String>? allowList}) async =>
      values.keys.toSet();
  @override
  Future<void> clear({Set<String>? allowList}) async {
    if (allowList == null) throw ArgumentError('Expected account-scoped keys');
    values.removeWhere((key, _) => allowList.contains(key));
  }
}

class MemorySessionStorage extends Fake implements sdk.LocalStorage {
  String? saved;
  @override
  Future<String?> accessToken() async => saved;
  @override
  Future<void> removePersistedSession() async => saved = null;
}

void main() {
  late MemoryJournal journal;
  late DeletionGatewayFake gateway;
  late List<String> localPurges;
  late List<String> receiptsCleared;
  late DeletionResult receiptStatus;
  late bool purgeFails;

  setUp(() {
    journal = MemoryJournal();
    gateway = DeletionGatewayFake();
    localPurges = [];
    receiptsCleared = [];
    receiptStatus = DeletionResult.unknown;
    purgeFails = false;
  });

  AccountDeletionController controller({
    bool enabled = true,
    bool hasPurge = true,
  }) {
    final result = AccountDeletionController(
      gateway: gateway,
      journal: journal,
      checkReceipt: (_) async => receiptStatus,
      clearPrivacyReceipts: (account) async => receiptsCleared.add(account),
      purgeAccountFiles: hasPurge
          ? (account) async {
              if (purgeFails) throw StateError('fixture filesystem');
              localPurges.add(account);
            }
          : null,
      pending: journal.intent,
      enabled: enabled,
    );
    addTearDown(result.dispose);
    return result;
  }

  Future<void> start(AccountDeletionController c, AccountScope scope) =>
      c.start(scope, password: 'fixture', confirmation: deletionConfirmation);

  test('CON-02 U-7: disabled, missing purge callback and invalid proof never submit', () async {
    final scope = AccountScope(a);
    await start(controller(enabled: false), scope);
    await start(controller(hasPurge: false), scope);
    await controller().start(
      scope,
      password: '',
      confirmation: deletionConfirmation,
    );
    await controller().start(
      scope,
      password: 'fixture',
      confirmation: 'cancel',
    );
    await start(controller(), AccountScope(b));
    expect(scope.isActive, isTrue);
    expect(journal.intent, isNull);
    expect(gateway.targets, isEmpty);
  });

  test('CON-02: a durable marker and complete scope closure precede cloud deletion', () async {
    final c = controller();
    final scope = AccountScope(a);
    final closing = Completer<void>();
    final startedClosing = Completer<void>();
    scope.onClose(() async {
      expect(journal.intent?.stage, DeletionStage.prepared);
      expect(scope.isActive, isFalse);
      startedClosing.complete();
      await closing.future;
    });
    final deleting = start(c, scope);
    await startedClosing.future;
    expect(c.pending?.accountId, a.id);
    expect(gateway.targets, isEmpty);
    final secondClose = scope.close();
    closing.complete();
    await Future.wait([secondClose, deleting]);
    expect(gateway.targets, [a.id]);
    expect(gateway.cleared, [a.id]);
    expect(localPurges, [a.id]);
    expect(receiptsCleared, [a.id]);
    expect(c.pending, isNull);
  });

  test(
    'CON-02: journal or resource closure failure prevents cloud deletion',
    () async {
      final c = controller();
      final scope = AccountScope(a);
      journal.failWrite = true;
      await start(c, scope);
      expect(scope.isActive, isTrue);
      expect(gateway.targets, isEmpty);
      journal.failWrite = false;
      var closes = 0;
      scope.onClose(() async {
        if (++closes == 1) throw StateError('fixture sync unavailable');
      });
      await start(c, scope);
      expect(gateway.targets, isEmpty);
      expect(c.pending?.stage, DeletionStage.prepared);
      await c.retry(password: 'fixture', confirmation: deletionConfirmation);
      expect(closes, 2);
      expect(gateway.targets, [a.id]);
      expect(journal.intent, isNull);
    },
  );

  test('CON-02: account switch during closure never submits against the replacement', () async {
    final c = controller();
    final scope = AccountScope(a);
    scope.onClose(() async => gateway.currentAccount = b);
    await start(c, scope);
    expect(c.pending?.stage, DeletionStage.prepared);
    expect(gateway.targets, isEmpty);
    await c.cancelBeforeSubmission();
    expect(journal.intent, isNull);
    expect(gateway.currentAccount, b);
    expect(localPurges, isEmpty);
  });

  test(
    'U-7: first definite rejection allows recovery and keeps local files',
    () async {
      gateway.result = DeletionResult.rejected;
      final c = controller();
      await start(c, AccountScope(a));
      expect(gateway.targets, [a.id]);
      expect(c.pending, isNull);
      expect(c.message, contains('rejected'));
      expect(localPurges, isEmpty);
      expect(gateway.currentAccount, a);
    },
  );

  test('U-7: lost acknowledgment survives restart and only confirmed receipt permits local purge', () async {
    gateway.timeout = true;
    final c = controller();
    await start(c, AccountScope(a));
    final original = journal.intent!;
    expect(original.stage, DeletionStage.submitted);
    final restarted = controller();
    gateway.currentAccount = null;
    await restarted.cancelBeforeSubmission();
    await restarted.retry();
    expect(restarted.pending?.receipt, original.receipt);
    expect(localPurges, isEmpty);

    receiptStatus = DeletionResult.confirmed;
    await restarted.retry();
    expect(gateway.targets, [a.id]);
    expect(localPurges, [a.id]);
    expect(receiptsCleared, [a.id]);
    expect(journal.intent, isNull);
  });

  test(
    'U-7: expired identity recovery requires A and resends the same receipt',
    () async {
      gateway.timeout = true;
      final c = controller();
      await start(c, AccountScope(a));
      gateway.currentAccount = null;
      gateway.reauthenticated = b;
      final restarted = controller();
      await restarted.recoverIdentity(
        'b@example.test',
        'fixture',
        deletionConfirmation,
      );
      expect(gateway.targets, [a.id]);
      gateway.reauthenticated = a;
      gateway.timeout = false;
      await restarted.recoverIdentity(
        'a@example.test',
        'fixture',
        deletionConfirmation,
      );
      expect(gateway.targets, [a.id, a.id]);
      expect(gateway.receipts.toSet(), hasLength(1));
      expect(journal.intent, isNull);
    },
  );

  test('U-7: confirmed local failure retries only local work and preserves another session', () async {
    final c = controller();
    purgeFails = true;
    await start(c, AccountScope(a));
    expect(c.pending?.stage, DeletionStage.confirmed);
    expect(gateway.currentAccount, isNull);
    expect(localPurges, isEmpty);
    gateway.currentAccount = b;
    purgeFails = false;
    final restarted = controller();
    await restarted.retry();
    expect(gateway.targets, [a.id]);
    expect(gateway.currentAccount, b);
    expect(localPurges, [a.id]);
    expect(receiptsCleared, [a.id]);
    expect(journal.intent, isNull);
  });

  test('CON-02: privacy cleanup drains writes and removes only target project and account versions', () async {
    final prefs = MemoryPreferences();
    final primary = DevicePrivacyAcceptanceStore(
      'project-a',
      preferences: prefs,
    );
    final other = DevicePrivacyAcceptanceStore('project-b', preferences: prefs);
    final writes = [
      primary.accept(a.id, 'v1'),
      primary.accept(a.id, 'v2'),
      primary.accept(b.id, 'v1'),
      other.accept(a.id, 'v1'),
      primary.removeAccountReceipts(a.id),
    ];
    await Future.wait(writes);
    expect(await primary.accepted(a.id, 'v1'), isFalse);
    expect(await primary.accepted(a.id, 'v2'), isFalse);
    expect(await primary.accepted(b.id, 'v1'), isTrue);
    expect(await other.accepted(a.id, 'v1'), isTrue);
  });
  testWidgets(
    'CON-02: restored pending deletion prevents auth and workout navigation',
    (tester) async {
      journal.intent = DeletionIntent(a.id, 'fixture', DeletionStage.submitted);
      final c = controller();
      final auth = auth_fixtures.FakeGateway()
        ..state = const AuthState.authenticated(a);
      addTearDown(auth.events.close);
      final prefs = MemoryPreferences();
      final privacy = DevicePrivacyAcceptanceStore(
        'fixture',
        preferences: prefs,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(
            gateway: auth,
            deletion: c,
            privacyStore: privacy,
            policy: const PrivacyPolicy(
              version: 'fixture',
              text: 'Fixture only',
            ),
            homeBuilder: (_, _, _) => const Text('Private workout'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Account deletion'), findsOneWidget);
      expect(find.text('Sign in'), findsNothing);
      expect(find.text('Accept privacy policy'), findsNothing);
      expect(find.text('Private workout'), findsNothing);
      expect(find.text('Cancel deletion'), findsNothing);
    },
  );
  test('CON-02: adapter clears only the deleted account session and its persisted token', () async {
    final first = provider_fixtures.fixtureSession(id: a.id);
    final second = provider_fixtures.fixtureSession(id: b.id);
    final provider = provider_fixtures.ProviderFake()..session = first;
    final prefs = MemorySessionStorage()..saved = jsonEncode(first.toJson());
    final adapter = SupabaseAuthGateway(provider, sessionStorage: prefs);
    addTearDown(() async {
      await adapter.dispose();
      await provider.events.close();
    });
    await adapter.clearDeletedSession(a.id);
    expect(provider.calls, [('signOut', 'local', null)]);
    expect(provider.currentSession, isNull);
    expect(prefs.saved, isNull);

    provider.session = second;
    prefs.saved = jsonEncode(second.toJson());
    await adapter.clearDeletedSession(a.id);
    expect(provider.calls, hasLength(1));
    expect(provider.currentSession?.user.id, b.id);
    expect(jsonDecode(prefs.saved!)['user']['id'], b.id);
  });

  test(
    'CON-02: account change while journaling cannot submit deletion',
    () async {
      final c = controller();
      journal.onWrite = (intent) {
        if (intent.stage == DeletionStage.submitted) gateway.currentAccount = b;
      };
      await start(c, AccountScope(a));
      expect(gateway.targets, isEmpty);
      expect(journal.intent?.stage, DeletionStage.submitted);
      expect(c.message, contains('original authenticated account'));
      expect(gateway.currentAccount, b);
      expect(localPurges, isEmpty);

      journal.onWrite = null;
      gateway.currentAccount = a;
      await c.retry(password: 'fixture', confirmation: deletionConfirmation);
      expect(gateway.targets, [a.id]);
      expect(journal.intent, isNull);
    },
  );

  test('CON-02 U-7: drain sync before closing SQLite and retry only target cleanup', () async {
    final directory = await Directory.systemTemp.createTemp('rr-delete-test-');
    final fixture = DeletionSqliteFixture(directory)
      ..open(a.id)
      ..open(b.id);
    addTearDown(() async {
      fixture.dispose();
      await directory.delete(recursive: true);
    });
    final privacy = DevicePrivacyAcceptanceStore(
      'deletion-sqlite-fixture',
      preferences: MemoryPreferences(),
    );
    await privacy.accept(a.id, 'v1');
    await privacy.accept(b.id, 'v1');
    final scope = AccountScope(a);
    final syncing = fixture.upload(a.id, () => scope.isActive);
    final closing = Completer<void>();
    scope.onClose(() => fixture.close(a.id));
    scope.onClose(() async {
      closing.complete();
      await syncing;
    });
    final c = AccountDeletionController(
      gateway: gateway,
      journal: journal,
      checkReceipt: (_) async =>
          throw StateError('Confirmed retry uses no network'),
      clearPrivacyReceipts: privacy.removeAccountReceipts,
      purgeAccountFiles: fixture.purge,
      pending: null,
      enabled: true,
    );
    addTearDown(c.dispose);

    final deletion = start(c, scope);
    await closing.future;
    expect(scope.isActive, isFalse);
    expect(gateway.targets, isEmpty);
    expect(fixture.events, isEmpty);
    fixture.uploadResult.complete();
    await deletion;
    expect(fixture.events, ['stale upload ignored', 'close account-a']);
    expect(gateway.targets, [a.id]);
    expect(gateway.currentAccount, isNull);
    expect(c.pending?.stage, DeletionStage.confirmed);
    expect(await fixture.file(a.id).exists(), isTrue);

    await c.retry();
    expect(gateway.targets, [a.id]);
    expect(journal.intent, isNull);
    expect(fixture.events.last, 'purge account-a');
    expect(await fixture.file(a.id).exists(), isFalse);
    expect(await fixture.file(b.id).exists(), isTrue);
    expect(fixture.setting(b.id), b.id);
    expect(await privacy.accepted(a.id, 'v1'), isFalse);
    expect(await privacy.accepted(b.id, 'v1'), isTrue);
  });
}
