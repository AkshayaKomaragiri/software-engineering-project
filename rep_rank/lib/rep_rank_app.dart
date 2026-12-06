import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'components/auth/account_deletion.dart';
import 'components/auth/account_deletion_view.dart';
import 'components/auth/account_scope.dart';
import 'components/auth/auth_gate.dart';
import 'components/auth/auth_gateway.dart';
import 'components/auth/privacy_acceptance.dart';
import 'theme/appearance.dart';
import 'theme/rep_rank_theme.dart';
import 'ui/screens/account_screen.dart';
import 'ui/screens/auth_screen.dart';
import 'workout/workout_home.dart';

typedef WorkoutServicesBuilder = FutureOr<WorkoutUiServices> Function(
  AccountScope scope,
  AuthGateway auth,
);
typedef ProgressScreenBuilder = Widget Function(
  BuildContext context,
  WorkoutUiServices services,
);

class RepRankApp extends StatelessWidget {
  const RepRankApp({
    super.key,
    required this.gateway,
    required this.privacyStore,
    required this.appearance,
    this.policy,
    this.deletion,
    this.workoutServicesBuilder,
    this.progressBuilder,
  });

  final AuthGateway gateway;
  final PrivacyAcceptanceStore privacyStore;
  final AppearanceController appearance;
  final PrivacyPolicy? policy;
  final AccountDeletionController? deletion;

  /// Construct account-owned adapters after privacy acceptance. Register
  /// cleanup on the supplied scope before starting account-specific I/O.
  final WorkoutServicesBuilder? workoutServicesBuilder;
  final ProgressScreenBuilder? progressBuilder;

  @override
  Widget build(BuildContext context) => AppearanceScope(
    controller: appearance,
    child: ListenableBuilder(
      listenable: appearance,
      builder: (context, _) => MaterialApp(
        title: 'Rep Rank',
        theme: repRankTheme(),
        darkTheme: repRankTheme(brightness: Brightness.dark),
        themeMode: appearance.mode,
        home: AuthGate(
          gateway: gateway,
          privacyStore: privacyStore,
          policy: policy,
          deletion: deletion,
          authScreensBuilder: repRankAuthScreens,
          restrictedAccountBuilder: (_, scope, auth, action) => AccountScreen(
            account: scope.account,
            gateway: auth,
            awaitingPrivacyPolicy: true,
            accountAction: action,
          ),
          homeBuilder: _buildPrivateHome,
        ),
      ),
    ),
  );

  Widget _buildPrivateHome(
    BuildContext context,
    AccountScope scope,
    AuthGateway auth,
  ) {
    final controller = deletion;
    final action =
        controller != null &&
            controller.enabled &&
            controller.purgeAccountFiles != null
        ? AccountDeletionButton(controller: controller, scope: scope)
        : null;
    final builder = workoutServicesBuilder;
    if (builder == null) {
      return AccountScreen(
        account: scope.account,
        gateway: auth,
        notice: 'Workout services are unavailable.',
        accountAction: action,
      );
    }
    return _WorkoutHomeLoader(
      key: ObjectKey(scope),
      scope: scope,
      auth: auth,
      createServices: builder,
      progressBuilder: progressBuilder,
      accountAction: action,
    );
  }
}

class _WorkoutHomeLoader extends StatefulWidget {
  const _WorkoutHomeLoader({
    super.key,
    required this.scope,
    required this.auth,
    required this.createServices,
    required this.progressBuilder,
    required this.accountAction,
  });

  final AccountScope scope;
  final AuthGateway auth;
  final WorkoutServicesBuilder createServices;
  final ProgressScreenBuilder? progressBuilder;
  final Widget? accountAction;

  @override
  State<_WorkoutHomeLoader> createState() => _WorkoutHomeLoaderState();
}

class _WorkoutHomeLoaderState extends State<_WorkoutHomeLoader> {
  late final _services = _load();

  Future<WorkoutUiServices> _load() async {
    final services = await widget.createServices(widget.scope, widget.auth);
    if (!identical(services.scope, widget.scope) ||
        !identical(services.auth, widget.auth)) {
      throw StateError('Workout services must use the active account scope.');
    }
    services.requireActive();
    return services;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<WorkoutUiServices>(
    future: _services,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final services = snapshot.data;
      if (services == null) {
        return AccountScreen(
          account: widget.scope.account,
          gateway: widget.auth,
          notice: 'Workouts could not load. Sign out and try again.',
          accountAction: widget.accountAction,
        );
      }
      final progress = widget.progressBuilder;
      return RepRankWorkoutHome(
        services: services,
        progressBuilder: progress == null
            ? null
            : (context) => progress(context, services),
        accountAction: widget.accountAction,
      );
    },
  );
}
