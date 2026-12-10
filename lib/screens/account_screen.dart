import 'package:flutter/material.dart';

import '../services/account_session_store.dart';
import '../services/reminder_api.dart';
import '../theme/nudgilo_tokens.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    this.session,
    required this.onSessionChanged,
  });

  final AccountSession? session;
  final ValueChanged<AccountSession?> onSessionChanged;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _form = GlobalKey<FormState>();
  bool _creatingAccount = false;
  bool _hidePassword = true;
  final _api = ReminderApi();
  late AccountSession? _session = widget.session;
  String _name = '';
  String _email = '';
  String _password = '';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  Future<void> _submit() async {
    final session = _session;
    if (_busy ||
        (session == null && !(_form.currentState?.validate() ?? false))) {
      return;
    }
    if (session == null) _form.currentState!.save();
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final AccountSession? next;
      if (session == null) {
        next = await _api.authenticate(
          email: _email,
          password: _password,
          name: _creatingAccount ? _name : null,
        );
        // Authentication has already succeeded. A device storage failure
        // should affect session restoration, not entry into the app.
        try {
          await AccountSessionStore.save(next);
        } catch (error) {
          debugPrint(
            'Could not save the account session: ${error.runtimeType}',
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Signed in, but this device could not save your session. '
                  'You may need to sign in again after closing the app.',
                ),
              ),
            );
          }
        }
      } else {
        await _api.signOut(session.token);
        await AccountSessionStore.clear();
        next = null;
      }
      if (!mounted) return;
      setState(() {
        _session = next;
        _creatingAccount = false;
        _password = '';
      });
      widget.onSessionChanged(next);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ReminderApiException
              ? error.message
              : 'Could not reach account services. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _switchMode() {
    _form.currentState?.reset();
    setState(() {
      _creatingAccount = !_creatingAccount;
      _hidePassword = true;
      _error = null;
    });
  }

  InputDecoration _fieldDecoration(String label, {Widget? suffixIcon}) {
    return InputDecoration(
      labelText: label,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Color(0xFFE4DFF0)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final action = session != null
        ? 'Sign out'
        : (_creatingAccount ? 'Create account' : 'Sign in');
    return Scaffold(
      backgroundColor: NColors.canvas,
      appBar: session == null ? null : AppBar(backgroundColor: NColors.canvas),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AutofillGroup(
                onDisposeAction: AutofillContextAction.cancel,
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFFEFEBFF), Color(0xFFFBE8F4)],
                          ),
                        ),
                        child: Column(
                          children: [
                            Image.asset(
                              'assets/brand/app_icon_512.png',
                              width: 64,
                              height: 64,
                            ),
                            const SizedBox(height: 12),
                            Text('Nudgilo', style: NText.h3),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        session != null
                            ? 'Your account'
                            : _creatingAccount
                            ? 'Create your account'
                            : 'Welcome back',
                        style: NText.h1,
                      ),
                      const SizedBox(height: 24),
                      if (session != null) ...[
                        Text(session.name, style: NText.h3),
                        Text(session.email),
                      ] else ...[
                        if (_creatingAccount) ...[
                          TextFormField(
                            decoration: _fieldDecoration('Name'),
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            onSaved: (value) => _name = value!.trim(),
                            validator: (value) =>
                                (value?.trim().isEmpty ?? true)
                                ? 'Enter your name.'
                                : null,
                          ),
                          const SizedBox(height: 16),
                        ],
                        TextFormField(
                          decoration: _fieldDecoration('Email'),
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.email],
                          onSaved: (value) => _email = value!.trim(),
                          validator: (value) =>
                              RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                  .hasMatch(value?.trim() ?? '')
                              ? null
                              : 'Enter a valid email address.',
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          obscureText: _hidePassword,
                          onSaved: (value) => _password = value!,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: [
                            _creatingAccount
                                ? AutofillHints.newPassword
                                : AutofillHints.password,
                          ],
                          decoration: _fieldDecoration(
                            'Password',
                            suffixIcon: IconButton(
                              tooltip: _hidePassword
                                  ? 'Show password'
                                  : 'Hide password',
                              icon: Icon(
                                _hidePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () => setState(
                                () => _hidePassword = !_hidePassword,
                              ),
                            ),
                          ),
                          validator: (value) {
                            final length = value?.length ?? 0;
                            if (length == 0) return 'Enter your password.';
                            if (length > 128 ||
                                (_creatingAccount && length < 8)) {
                              return 'Use a password of 8 to 128 characters.';
                            }
                            return null;
                          },
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: NColors.brand,
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: _busy
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(action),
                      ),
                      if (session == null)
                        TextButton(
                          onPressed: _busy ? null : _switchMode,
                          child: Text(
                            _creatingAccount
                                ? 'Already have an account? Sign in'
                                : 'New to Nudgilo? Create an account',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
