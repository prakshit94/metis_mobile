import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../components/workspace/workspace_body.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';

class TwoFactorScreen extends StatefulWidget {
  const TwoFactorScreen({super.key});
  @override
  State<TwoFactorScreen> createState() => _TwoFactorScreenState();
}

class _TwoFactorScreenState extends State<TwoFactorScreen> {
  final code = TextEditingController();
  Map<String, dynamic>? setup;
  bool busy = false;
  String? error;
  String? notice;
  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() task) async {
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      await task();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not complete verification. Check the code and connection, or sign in again if the challenge expired.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> verify() async {
    if (code.text.trim().isEmpty) return;
    final auth = context.read<AuthProvider>();
    await run(() async {
      final recovery = await auth.verifyTwoFactor(code.text.trim());
      if (!mounted) return;
      if (recovery.isNotEmpty) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (c) => AlertDialog(
            title: const Text('Save your recovery codes'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Keep these codes in a safe place. Each can be used once when your normal verification method is unavailable.',
                  ),
                  const SizedBox(height: 16),
                  SelectableText(recovery.join('\n')),
                ],
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('I saved my codes'),
              ),
            ],
          ),
        );
      }
      if (mounted) Navigator.pop(context, true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final challenge = auth.challenge ?? {};
    final enrollment = challenge['enrollment_required'] == true;
    final method = setup?['method'] ?? challenge['method'];
    return PopScope(
      canPop: !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !auth.isAuthenticated) auth.cancelChallenge();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Secure sign in')),
        body: WorkspaceBody(
          maxWidth: 560,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 48,
                color: AppTheme.primary,
              ),
              const SizedBox(height: 20),
              Text(
                enrollment ? 'Set up two-step verification' : 'Verify it’s you',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                enrollment
                    ? 'Choose a method, then enter its verification code to finish signing in.'
                    : 'Enter the code from your ${method == 'email' ? 'verification email' : 'authenticator app'}, or use a recovery code.',
              ),
              const SizedBox(height: 24),
              if (enrollment && setup == null) ...[
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          final result = await auth.setupTwoFactor(
                            'authenticator',
                          );
                          if (mounted) setState(() => setup = result);
                        }),
                  icon: const Icon(Icons.security),
                  label: const Text('Use an authenticator app'),
                ),
                if (challenge['email_available'] != false)
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => run(() async {
                            final result = await auth.setupTwoFactor('email');
                            if (mounted) setState(() => setup = result);
                          }),
                    icon: const Icon(Icons.email_outlined),
                    label: const Text('Use email verification'),
                  ),
              ] else ...[
                if (setup?['secret'] != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Add an account in your authenticator app using this setup key:',
                          ),
                          const SizedBox(height: 12),
                          SelectableText(
                            '${setup!['secret']}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          const Text('Then enter the generated code below.'),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: code,
                  autofocus: true,
                  enabled: !busy,
                  maxLength: 64,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Verification or recovery code',
                  ),
                  onSubmitted: (_) {
                    if (!busy) verify();
                  },
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: busy ? null : verify,
                  child: Text(busy ? 'Verifying…' : 'Verify & sign in'),
                ),
                if (method == 'email')
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => run(() async {
                            await auth.sendTwoFactorEmail();
                            if (mounted) {
                              setState(
                                () => notice = 'Verification email sent.',
                              );
                            }
                          }),
                    child: const Text('Resend verification email'),
                  ),
              ],
              if (notice != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    notice!,
                    style: const TextStyle(color: AppTheme.success),
                  ),
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    error!,
                    style: const TextStyle(color: AppTheme.danger),
                  ),
                ),
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
