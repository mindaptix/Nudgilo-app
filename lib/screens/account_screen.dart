import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/account_deletion.dart';
import '../services/account_session_store.dart';
import '../services/reminder_api.dart';
import '../theme/nudgilo_tokens.dart';
import '../widgets/animated_wave_mascot.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    this.session,
    this.api,
    required this.onSessionChanged,
  });

  final AccountSession? session;
  final ReminderApi? api;
  final ValueChanged<AccountSession?> onSessionChanged;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen>
    with TickerProviderStateMixin {
  final _form = GlobalKey<FormState>();
  bool _creatingAccount = false;
  bool _hidePassword = true;
  late final _api = widget.api ?? ReminderApi();
  late AccountSession? _session = widget.session;
  String _name = '';
  String _email = '';
  String _password = '';
  bool _busy = false;
  String? _error;

  late final AnimationController _introController;
  late final AnimationController _ballController;
  int _throwCount = 0;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    );
    _ballController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5800),
    );

    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    if (isTestBinding) {
      _introController.value = 1.0;
      _ballController.value = 0.0;
    } else {
      _introController.addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          _ballController.forward(from: 0);
        }
      });
      _ballController.addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _throwCount++);
          _ballController.forward(from: 0);
        }
      });
      _introController.forward();
    }
  }

  @override
  void dispose() {
    _introController.dispose();
    _ballController.dispose();
    if (widget.api == null) _api.close();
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

  Future<void> _deleteAccount() async {
    final session = _session;
    if (_busy || session == null) return;
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountDialog(
        email: session.email,
        onDelete: (password) =>
            _api.deleteAccount(email: session.email, password: password),
      ),
    );
    if (deleted != true) return;
    if (mounted) setState(() => _busy = true);
    final cleared = await clearDeletedAccountData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cleared
              ? 'Your account was deleted.'
              : 'Your account was deleted, but some data may remain on this '
                    'phone. Uninstall Nudgilo to remove it.',
        ),
      ),
    );
    setState(() {
      _session = null;
      _busy = false;
    });
    widget.onSessionChanged(null);
  }

  void _setMode(bool createAccount) {
    if (_creatingAccount == createAccount) return;
    _form.currentState?.reset();
    setState(() {
      _creatingAccount = createAccount;
      _hidePassword = true;
      _error = null;
    });
  }

  InputDecoration _fieldDecoration(
    String label, {
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(prefixIcon, color: NColors.brand, size: 20),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: NColors.canvas,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: NColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: NColors.brand, width: 1.8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final action = session != null
        ? 'Sign out'
        : (_creatingAccount ? 'Create account' : 'Sign in');
    return PopScope(
      // Leaving midway would keep the app open on a deleted account.
      canPop: !_busy,
      child: Scaffold(
      backgroundColor: NColors.canvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final screenW = constraints.maxWidth;
          final safeTop = MediaQuery.of(context).padding.top;
          final bannerW = math.min(screenW, 440.0);
          final bannerLeft = (screenW - bannerW) / 2;
          final backOffset = session != null ? 48.0 : 0.0;
          final handX = bannerLeft + (bannerW / 2) + 46.0 + 64.0;
          final handY = safeTop + backOffset + 38.0;

          return Stack(
            children: [
              SingleChildScrollView(
                child: Column(
                  children: [
                    // Deep Indigo Hero Header (Concept A)
                    Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF2001BE), Color(0xFF5B3DF5)],
                        ),
                      ),
                      child: SafeArea(
                        bottom: false,
                        child: Column(
                          children: [
                            if (session != null)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.arrow_back_rounded,
                                    color: Colors.white,
                                  ),
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                              ),
                            Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 440),
                                child: _AccountHeroBanner(
                                  controller: _introController,
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),
                          ],
                        ),
                      ),
                    ),

                    // Overlapping Floating White Card
                    Transform.translate(
                      offset: const Offset(0, -22),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                22,
                                18,
                                22,
                                16,
                              ),
                      decoration: BoxDecoration(
                        color: NColors.white,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: NColors.line),
                        boxShadow: [
                          BoxShadow(
                            color: NColors.brandDeep.withValues(alpha: 0.08),
                            blurRadius: 30,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: AutofillGroup(
                        onDisposeAction: AutofillContextAction.cancel,
                        child: Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (session == null) ...[
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEDEBF5),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      _ModeTab(
                                        label: 'Sign in',
                                        selected: !_creatingAccount,
                                        onTap: _busy
                                            ? null
                                            : () => _setMode(false),
                                      ),
                                      _ModeTab(
                                        label: 'Create account',
                                        selected: _creatingAccount,
                                        onTap: _busy
                                            ? null
                                            : () => _setMode(true),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              Text(
                                session != null
                                    ? 'Your account'
                                    : _creatingAccount
                                    ? 'Create your account'
                                    : 'Welcome back',
                                style: NText.h1,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                session != null
                                    ? 'Manage your Nudgilo cloud sync.'
                                    : 'Speak in Hindi, English or Hinglish — we’ll nudge you on time.',
                                style: NText.caption.copyWith(
                                  fontSize: 13,
                                  color: NColors.muted,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (session != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: NColors.canvas,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: NColors.line),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          gradient: NColors.aiGradient,
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: Center(
                                          child: Text(
                                            session.name.isNotEmpty
                                                ? session.name[0].toUpperCase()
                                                : 'N',
                                            style: NText.h3.copyWith(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(session.name, style: NText.h3),
                                            const SizedBox(height: 2),
                                            Text(
                                              session.email,
                                              style: NText.caption,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ] else ...[
                                if (_creatingAccount) ...[
                                  TextFormField(
                                    decoration: _fieldDecoration(
                                      'Name',
                                      prefixIcon: Icons.person_outline_rounded,
                                    ),
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [AutofillHints.name],
                                    onSaved: (value) => _name = value!.trim(),
                                    validator: (value) =>
                                        (value?.trim().isEmpty ?? true)
                                        ? 'Enter your name.'
                                        : null,
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                TextFormField(
                                  decoration: _fieldDecoration(
                                    'Email',
                                    prefixIcon: Icons.mail_outline_rounded,
                                  ),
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
                                const SizedBox(height: 14),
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
                                    prefixIcon: Icons.lock_outline_rounded,
                                    suffixIcon: IconButton(
                                      tooltip: _hidePassword
                                          ? 'Show password'
                                          : 'Hide password',
                                      icon: Icon(
                                        _hidePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: NColors.muted,
                                      ),
                                      onPressed: () => setState(
                                        () => _hidePassword = !_hidePassword,
                                      ),
                                    ),
                                  ),
                                  validator: (value) {
                                    final length = value?.length ?? 0;
                                    if (length == 0) {
                                      return 'Enter your password.';
                                    }
                                    if (length > 128 ||
                                        (_creatingAccount && length < 8)) {
                                      return 'Use a password of 8 to 128 characters.';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                              if (_error != null) ...[
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: NColors.travelBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _error!,
                                    style: NText.caption.copyWith(
                                      color: const Color(0xFFB2401F),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 18),
                              Container(
                                height: 54,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: NColors.brand.withValues(
                                        alpha: 0.35,
                                      ),
                                      blurRadius: 20,
                                      spreadRadius: -6,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: FilledButton(
                                  onPressed: _busy ? null : _submit,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: NColors.brand,
                                    minimumSize: const Size.fromHeight(54),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    textStyle: NText.button,
                                  ),
                                  child: _busy
                                      ? const SizedBox.square(
                                          dimension: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(action),
                                ),
                              ),
                              if (session != null) ...[
                                const SizedBox(height: 6),
                                TextButton(
                                  onPressed: _busy ? null : _deleteAccount,
                                  child: Text(
                                    'Delete account',
                                    style: NText.label.copyWith(
                                      color: _deleteColor,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                              if (session == null) ...[
                                const SizedBox(height: 6),
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _setMode(!_creatingAccount),
                                  child: Text(
                                    _creatingAccount
                                        ? 'Already have an account? Sign in'
                                        : 'New to Nudgilo? Create an account',
                                    style: NText.label.copyWith(
                                      color: NColors.brand,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
                  ],
                ),
              ),
              // Ball flights stay inside the deep indigo hero area above the white card
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: safeTop + backOffset + 148.0,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([
                      _introController,
                      _ballController,
                    ]),
                    builder: (context, _) {
                      if (_introController.value < 0.98 ||
                          !_ballController.isAnimating) {
                        return const SizedBox.shrink();
                      }
                      return CustomPaint(
                        painter: _ScreenBallPainter(
                          progress: _ballController.value,
                          throwVariant: _throwCount % 4,
                          handOffset: Offset(handX, handY),
                          screenSize: Size(
                            screenW,
                            safeTop + backOffset + 148.0,
                          ),
                          safeTop: safeTop,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }
}

const _deleteColor = Color(0xFFBE123C);

/// Confirms deletion with the password. Pops true once the server has deleted
/// the account.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.email, required this.onDelete});

  final String email;
  final Future<void> Function(String password) onDelete;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy || _password.text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onDelete(_password.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is ReminderApiException
            ? error.message
            : 'Could not reach account services. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      scrollable: true,
      title: const Text('Delete account?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This permanently deletes ${widget.email}, along with all '
            'reminders, to-dos, and alarms on this phone. '
            'You cannot undo this.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            obscureText: true,
            enabled: !_busy,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: const [AutofillHints.password],
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _delete(),
            decoration: InputDecoration(
              labelText: 'Enter your password',
              errorText: _error,
              errorMaxLines: 3,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy || _password.text.isEmpty ? null : _delete,
          style: FilledButton.styleFrom(backgroundColor: _deleteColor),
          child: Text(_busy ? 'Deleting…' : 'Delete account'),
        ),
      ],
    ),
  );
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: NMotion.fast,
          height: 38,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: NText.label.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? NColors.ink : NColors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountHeroBanner extends StatelessWidget {
  const _AccountHeroBanner({required this.controller});

  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 148,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final centerX = width / 2;
          final centeredLogoLeft = centerX - 32.0;

          return AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final v = controller.value;

              // Stage 1 (0.0 -> 0.42): Mascot slowly pushes logo from left to center with 2 hands.
              final pushT = Curves.easeOutCubic.transform(
                (v / 0.42).clamp(0.0, 1.0),
              );
              final logoLeft = -80.0 + (centeredLogoLeft + 80.0) * pushT;

              // Stage 1 (0.00 -> 0.42): pushing=true, showBall=false
              // Stage 2 (0.42 -> 0.68): pushing=false, showBall=false (empty hands going right)
              // Stage 3 (0.68 -> 0.98): pushing=false, showBall=true (comes back with ball)
              // Stage 4 (>= 0.98): ball flies around the whole screen and returns to his hand
              final double mascotLeft;
              final bool isPushing;
              final bool showBall;
              if (v < 0.42) {
                isPushing = true;
                showBall = false;
                mascotLeft = logoLeft - 68.0;
              } else if (v < 0.68) {
                isPushing = false;
                showBall = false;
                final exitT = Curves.easeInOutCubic.transform(
                  ((v - 0.42) / 0.26).clamp(0.0, 1.0),
                );
                mascotLeft =
                    (centeredLogoLeft - 68.0) +
                    ((width + 24.0) - (centeredLogoLeft - 68.0)) * exitT;
              } else {
                isPushing = false;
                showBall = v < 0.98;
                final returnT = Curves.easeOutCubic.transform(
                  ((v - 0.68) / 0.32).clamp(0.0, 1.0),
                );
                final targetRight = centerX + 46.0;
                mascotLeft =
                    (width + 24.0) + (targetRight - (width + 24.0)) * returnT;
              }

              final walkHop = v < 0.96
                  ? -4.0 * math.sin(v * 20 * math.pi).abs()
                  : 0.0;
              final titleOpacity = ((v - 0.36) / 0.16).clamp(0.0, 1.0);

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // Subtle glowing rings on the deep indigo hero
                  Positioned(
                    left: -40,
                    top: -36,
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 18,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: -28,
                    top: 10,
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFF4FA3).withValues(alpha: 0.12),
                      ),
                    ),
                  ),

                  // Nudgilo logo pushed into center
                  Positioned(
                    left: logoLeft,
                    top: 14,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.asset(
                          'assets/brand/app_icon_512.png',
                          width: 64,
                          height: 64,
                        ),
                      ),
                    ),
                  ),

                  // Nudgilo title & tagline fade in under centered logo
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 86,
                    child: Opacity(
                      opacity: titleOpacity,
                      child: Column(
                        children: [
                          Text(
                            'Nudgilo',
                            textAlign: TextAlign.center,
                            style: NText.h2.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'A little nudge. Right on time.',
                            textAlign: TextAlign.center,
                            style: NText.caption.copyWith(
                              color: const Color(0xFFCFC4FF),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Mascot pushing with 2 hands, leaving empty-handed to the right, then returning with ball
                  Positioned(
                    left: mascotLeft,
                    top: 8 + walkHop,
                    child: AnimatedWaveMascot(
                      size: 78,
                      pushing: isPushing,
                      showBall: showBall,
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _ScreenBallPainter extends CustomPainter {
  const _ScreenBallPainter({
    required this.progress,
    required this.throwVariant,
    required this.handOffset,
    required this.screenSize,
    required this.safeTop,
  });

  final double progress;
  final int throwVariant;
  final Offset handOffset;
  final Size screenSize;
  final double safeTop;

  Path _buildFlightPath() {
    final leftEdge = 20.0;
    final rightEdge = screenSize.width - 20.0;
    final topY = safeTop + 12.0;
    final bottomY = (screenSize.height - 16.0).clamp(
      topY + 60.0,
      screenSize.height,
    );
    final midY = (topY + bottomY) / 2;

    switch (throwVariant) {
      case 1:
        // Low swoop across bottom-left -> high arc top-left -> back to hand
        return Path()
          ..moveTo(handOffset.dx, handOffset.dy)
          ..quadraticBezierTo(
            screenSize.width * 0.55,
            bottomY + 8,
            leftEdge + 12,
            bottomY - 8,
          )
          ..quadraticBezierTo(
            leftEdge - 6,
            midY,
            leftEdge + 16,
            topY + 12,
          )
          ..quadraticBezierTo(
            screenSize.width * 0.55,
            topY - 6,
            handOffset.dx,
            handOffset.dy,
          );
      case 2:
        // Right corner bounce -> across top -> left corner -> back to hand
        return Path()
          ..moveTo(handOffset.dx, handOffset.dy)
          ..quadraticBezierTo(
            rightEdge + 4,
            midY,
            rightEdge - 8,
            topY + 14,
          )
          ..quadraticBezierTo(
            screenSize.width * 0.5,
            topY - 8,
            leftEdge + 10,
            topY + 24,
          )
          ..quadraticBezierTo(
            screenSize.width * 0.48,
            bottomY,
            handOffset.dx,
            handOffset.dy,
          );
      case 3:
        // Figure-8 inside the blue hero area
        return Path()
          ..moveTo(handOffset.dx, handOffset.dy)
          ..quadraticBezierTo(
            rightEdge,
            bottomY,
            screenSize.width * 0.52,
            midY + 12,
          )
          ..quadraticBezierTo(
            leftEdge,
            topY,
            leftEdge + 14,
            bottomY - 10,
          )
          ..quadraticBezierTo(
            screenSize.width * 0.56,
            topY + 4,
            handOffset.dx,
            handOffset.dy,
          );
      default:
        // High arc to top-left -> bounce bottom-left -> sweep back to hand
        return Path()
          ..moveTo(handOffset.dx, handOffset.dy)
          ..quadraticBezierTo(
            screenSize.width * 0.5,
            topY - 8,
            leftEdge + 8,
            topY + 18,
          )
          ..quadraticBezierTo(
            leftEdge - 4,
            midY,
            leftEdge + 18,
            bottomY - 12,
          )
          ..quadraticBezierTo(
            screenSize.width * 0.58,
            bottomY + 6,
            handOffset.dx,
            handOffset.dy,
          );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildFlightPath();

    const flightFraction = 3800.0 / 5800.0;
    final bool isFlying = progress <= flightFraction;
    final Offset pos;
    if (!isFlying) {
      // Hold the caught ball in the mascot's hand for 2 seconds before throwing again.
      pos = handOffset;
    } else {
      final flightProgress = (progress / flightFraction).clamp(0.0, 1.0);
      final metrics = path.computeMetrics().toList();
      if (metrics.isEmpty) return;
      final metric = metrics.first;
      final tangent = metric.getTangentForOffset(metric.length * flightProgress);
      if (tangent == null) return;
      pos = tangent.position;
    }

    // Subtle trail glow only while flying around the screen
    if (isFlying) {
      canvas.drawCircle(
        pos,
        13,
        Paint()..color = const Color(0xFFFF4FA3).withValues(alpha: 0.22),
      );
    }
    // Pink ball matching AnimatedWaveMascot
    canvas.drawCircle(
      pos,
      8.5,
      Paint()..color = const Color(0xFFFF4FA3),
    );
    canvas.drawCircle(
      pos,
      8.5,
      Paint()
        ..color = const Color(0xFF1B1640)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(_ScreenBallPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.throwVariant != throwVariant ||
      oldDelegate.handOffset != handOffset ||
      oldDelegate.screenSize != screenSize;
}
