import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/hosted_account.dart';

class HostedAccountDialog extends StatefulWidget {
  const HostedAccountDialog({super.key, required this.account});
  final HostedAccount account;

  @override
  State<HostedAccountDialog> createState() => _HostedAccountDialogState();
}

class _HostedAccountDialogState extends State<HostedAccountDialog> {
  static const _newPasswordHint =
      'New accounts need a password with a lowercase letter, an uppercase letter, a number, and a symbol such as !.';

  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit({bool create = false}) async {
    final signedIn = widget.account.signedIn;
    if (!signedIn && (_email.text.trim().isEmpty || _password.text.isEmpty)) {
      setState(() => _message = 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (signedIn) {
        await widget.account.signOut();
      } else if (create) {
        if (!await widget.account.signUp(_email.text.trim(), _password.text)) {
          if (!mounted) return;
          _password.clear();
          setState(
            () => _message = 'Check your email to confirm your account, then return here to sign in.',
          );
          return;
        }
      } else {
        await widget.account.signIn(_email.text.trim(), _password.text);
      }
      if (mounted) Navigator.of(context).pop();
    } on AuthWeakPasswordException catch (error) {
      if (mounted) {
        setState(() {
          _message = error.reasons.contains('pwned')
              ? 'Choose a different, unique password. This password is too common or has appeared in a data breach.'
              : error.reasons.contains('length')
              ? 'Choose a longer password.'
              : 'That password didn’t meet the requirements above.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = signedIn
              ? 'Could not complete sign-out. Check your connection and try again.'
              : 'Could not complete the request. Check your connection and account details, then try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = widget.account.signedIn;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: const Text('SmartSol cloud account'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'An account and internet connection are needed for hosted reports. Recording and on-device insights work offline.',
              ),
              if (!signedIn) ...[
                TextField(
                  controller: _email,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                TextField(
                  controller: _password,
                  enabled: !_busy,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(_newPasswordHint),
                ),
              ],
              if (_busy) const LinearProgressIndicator(),
              if (_message case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(liveRegion: true, child: Text(message)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          if (!signedIn)
            TextButton(
              onPressed: _busy ? null : () => _submit(create: true),
              child: const Text('Create account'),
            ),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(signedIn ? 'Sign out' : 'Sign in'),
          ),
        ],
      ),
    );
  }
}
