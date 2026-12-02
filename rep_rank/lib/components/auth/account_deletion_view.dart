import 'package:material_ui/material_ui.dart';

import 'account_deletion.dart';
import 'account_scope.dart';

class AccountDeletionButton extends StatelessWidget {
  const AccountDeletionButton({
    super.key,
    required this.controller,
    required this.scope,
  });

  final AccountDeletionController controller;
  final AccountScope scope;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: controller.canStart
        ? () async {
            final proof = await _confirm(context);
            if (!context.mounted || proof == null) return;
            await controller.start(
              scope,
              password: proof.$2,
              confirmation: proof.$3,
            );
            if (context.mounted &&
                controller.pending == null &&
                controller.message != null) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(controller.message!)));
            }
          }
        : null,
    child: const Text('Delete account'),
  );
}

class PendingAccountDeletionScreen extends StatelessWidget {
  const PendingAccountDeletionScreen({super.key, required this.controller});

  final AccountDeletionController controller;

  @override
  Widget build(BuildContext context) {
    final stage = controller.pending!.stage;
    return Scaffold(
      appBar: AppBar(title: const Text('Account deletion')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              controller.message ??
                  'Your account is locked while deletion is pending.',
            ),
            if (controller.busy) const CircularProgressIndicator(),
            if (!controller.busy && stage != DeletionStage.prepared)
              TextButton(
                onPressed: controller.retry,
                child: const Text('Check or retry cleanup'),
              ),
            if (!controller.busy &&
                stage != DeletionStage.confirmed &&
                controller.canSubmit)
              TextButton(
                onPressed: () async {
                  final proof = await _confirm(context);
                  if (context.mounted && proof != null) {
                    await controller.retry(
                      password: proof.$2,
                      confirmation: proof.$3,
                    );
                  }
                },
                child: const Text('Re-enter password'),
              ),
            if (!controller.busy &&
                stage != DeletionStage.confirmed &&
                controller.canRecoverIdentity)
              TextButton(
                onPressed: () async {
                  final proof = await _confirm(context, requestEmail: true);
                  if (context.mounted && proof != null) {
                    await controller.recoverIdentity(
                      proof.$1,
                      proof.$2,
                      proof.$3,
                    );
                  }
                },
                child: const Text('Verify your identity again'),
              ),
            if (!controller.busy && stage == DeletionStage.prepared)
              TextButton(
                onPressed: controller.cancelBeforeSubmission,
                child: const Text('Cancel deletion'),
              ),
          ],
        ),
      ),
    );
  }
}

Future<(String, String, String)?> _confirm(
  BuildContext context, {
  bool requestEmail = false,
}) => showDialog<(String, String, String)>(
  context: context,
  useRootNavigator: false,
  builder: (_) => _DeletionConfirmationDialog(requestEmail: requestEmail),
);

class _DeletionConfirmationDialog extends StatefulWidget {
  const _DeletionConfirmationDialog({required this.requestEmail});
  final bool requestEmail;

  @override
  State<_DeletionConfirmationDialog> createState() =>
      _DeletionConfirmationDialogState();
}

class _DeletionConfirmationDialogState
    extends State<_DeletionConfirmationDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Permanently delete your account?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Your account and saved workouts will be removed. Enter your password and type DELETE to confirm.',
          ),
          if (widget.requestEmail)
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Account email'),
            ),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Current password'),
          ),
          TextField(
            controller: _confirmation,
            decoration: const InputDecoration(labelText: 'Type DELETE'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_password.text.isNotEmpty &&
              _confirmation.text == deletionConfirmation) {
            Navigator.of(context)
                .pop((_email.text, _password.text, _confirmation.text));
          }
        },
        child: const Text('Delete permanently'),
      ),
    ],
  );
}
