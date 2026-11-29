import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/hosted_account.dart';

enum _AccountStep { choose, signIn, register, confirmEmail }

class HostedAccountDialog extends StatefulWidget {
  const HostedAccountDialog({super.key, required this.account});

  final HostedAccount account;

  @override
  State<HostedAccountDialog> createState() => _HostedAccountDialogState();
}

class _HostedAccountDialogState extends State<HostedAccountDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  _AccountStep _step = _AccountStep.choose;
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _open(_AccountStep step) {
    FocusScope.of(context).unfocus();
    _password.clear();
    setState(() {
      _step = step;
      _error = null;
      _showPassword = false;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final signedIn = widget.account.signedIn;
    final create = _step == _AccountStep.register;
    final email = _email.text.trim();
    final password = _password.text;
    if (!signedIn && (email.isEmpty || password.isEmpty)) {
      setState(() => _error = 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (signedIn) {
        await widget.account.signOut();
      } else if (create) {
        final hasSession = await widget.account.signUp(email, password);
        if (!mounted) return;
        if (!hasSession) {
          _open(_AccountStep.confirmEmail);
          return;
        }
        TextInput.finishAutofillContext();
      } else {
        await widget.account.signIn(email, password);
        if (!mounted) return;
        TextInput.finishAutofillContext();
      }
      if (mounted) Navigator.of(context).pop();
    } on AuthWeakPasswordException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.reasons.contains('pwned')
            ? 'Choose a different, unique password. This one is too common or has appeared in a data breach.'
            : error.reasons.contains('length')
            ? 'Choose a longer password.'
            : 'That password didn’t meet the requirements above.';
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = switch (error.code) {
          'invalid_credentials' =>
            'That email or password didn’t match. Check both and try again.',
          'email_not_confirmed' =>
            'Confirm your email using the message from SmartSol, then sign in.',
          'email_address_not_authorized' => 'SmartSol couldn’t send a confirmation email to this address. Ask the staging organizer for help.',
          'over_email_send_rate_limit' || 'over_request_rate_limit' =>
            'Too many requests. Wait a few minutes and try again.',
          _ => _fallbackError(signedIn),
        },
      );
    } catch (_) {
      if (mounted) setState(() => _error = _fallbackError(signedIn));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _fallbackError(bool signedIn) => signedIn
      ? 'Could not sign out. Check your connection and try again.'
      : 'Could not complete the request. Check your connection and try again.';

  @override
  Widget build(BuildContext context) {
    final signedIn = widget.account.signedIn;
    final step = signedIn ? _AccountStep.choose : _step;
    final choosing = step == _AccountStep.choose;
    final title = switch (step) {
      _AccountStep.choose => 'SmartSol cloud account',
      _AccountStep.signIn => 'Sign in',
      _AccountStep.register => 'Create your account',
      _AccountStep.confirmEmail => 'Check your email',
    };

    return PopScope(
      canPop: !_busy && choosing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy && !choosing) _open(_AccountStep.choose);
      },
      child: AlertDialog(
        scrollable: true,
        constraints: const BoxConstraints(maxWidth: 460),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        icon: Icon(switch (step) {
          _AccountStep.choose => Icons.cloud_outlined,
          _AccountStep.signIn => Icons.login_rounded,
          _AccountStep.register => Icons.person_add_alt_1_outlined,
          _AccountStep.confirmEmail => Icons.mark_email_unread_outlined,
        }),
        title: Text(title),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (signedIn)
                const Text(
                  'You’re signed in. Signing out keeps your recordings and on-device reports on this phone.',
                )
              else
                switch (step) {
                  _AccountStep.choose => _accountChoices(),
                  _AccountStep.signIn => _credentials(register: false),
                  _AccountStep.register => _credentials(register: true),
                  _AccountStep.confirmEmail => const Text(
                    'Open the confirmation message, verify your email, then return to SmartSol to sign in.',
                  ),
                },
              if (_busy) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(
                  semanticsLabel: 'Contacting SmartSol sign-in',
                ),
              ],
              if (_error case final error?) ...[
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy
                ? null
                : () {
                    if (choosing) {
                      Navigator.of(context).pop();
                    } else {
                      _open(_AccountStep.choose);
                    }
                  },
            child: Text(choosing ? 'Close' : 'Back'),
          ),
          if (signedIn)
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: const Text('Sign out'),
            )
          else if (step == _AccountStep.confirmEmail)
            FilledButton(
              onPressed: () => _open(_AccountStep.signIn),
              child: const Text('Go to sign in'),
            )
          else if (!choosing)
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                _busy
                    ? 'Please wait…'
                    : step == _AccountStep.register
                    ? 'Create account'
                    : 'Sign in',
              ),
            ),
        ],
      ),
    );
  }

  Widget _accountChoices() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Use a cloud account for hosted reports. Recording and on-device insights still work offline.',
        ),
        const SizedBox(height: 20),
        _AccountChoice(
          title: 'Register a new account',
          description: 'Create an account and verify your email.',
          icon: Icons.person_add_alt_1_outlined,
          onTap: () => _open(_AccountStep.register),
        ),
        const SizedBox(height: 10),
        _AccountChoice(
          title: 'Sign in to an existing account',
          description: 'Use the email and password you already set up.',
          icon: Icons.login_rounded,
          onTap: () => _open(_AccountStep.signIn),
        ),
      ],
    );
  }

  Widget _credentials({required bool register}) {
    final theme = Theme.of(context);
    return AutofillGroup(
      key: ValueKey(register),
      onDisposeAction: AutofillContextAction.cancel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            register
                ? 'Use an email address you can open to confirm your account.'
                : 'Enter the email and password for your SmartSol account.',
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Email address',
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _password,
            enabled: !_busy,
            obscureText: !_showPassword,
            enableSuggestions: false,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            autofillHints: [
              register ? AutofillHints.newPassword : AutofillHints.password,
            ],
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                tooltip: _showPassword ? 'Hide password' : 'Show password',
                onPressed: _busy
                    ? null
                    : () => setState(() => _showPassword = !_showPassword),
                icon: Icon(
                  _showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
            ),
          ),
          if (register) ...[
            const SizedBox(height: 14),
            DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Password requirements',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Use a lowercase letter, an uppercase letter, a number, and a symbol such as !.',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AccountChoice extends StatelessWidget {
  const _AccountChoice({
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: theme.colorScheme.outlineVariant),
    );
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Icon(icon, color: theme.colorScheme.primary),
        title: Text(title, style: theme.textTheme.titleSmall),
        subtitle: Text(description),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
