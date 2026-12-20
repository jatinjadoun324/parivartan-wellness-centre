import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../application/auth_controller.dart';

/// Invite-only email/password login screen (OD-07).
/// Intentionally contains NO public sign-up button or registration route.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _resetMode = false;
  bool _submitting = false;
  String? _error;
  String? _message;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
      _message = null;
    });

    final controller = ref.read(authControllerProvider.notifier);
    if (_resetMode) {
      final failure = await controller.requestPasswordReset(
        _emailController.text,
      );
      if (!mounted) return;
      setState(() {
        _submitting = false;
        if (failure != null) {
          _error = failure.message;
        } else {
          _message =
              'If an account exists for that email, a reset link has been sent.';
        }
      });
      return;
    }

    final failure = await controller.signIn(
      email: _emailController.text,
      password: _passwordController.text,
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _error = failure?.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'PARIVARTAN',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: ParivartanColors.warmOrange,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.5,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _resetMode ? 'Reset Password' : 'Sign In',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                color: ParivartanColors.charcoal,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Invite-only access for PARIVARTAN members and coaches.',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: ParivartanColors.mutedText,
                                  ),
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          key: const Key('login_email_field'),
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(
                            labelText: 'Email address',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            final trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty || !trimmed.contains('@')) {
                              return 'Enter a valid email address.';
                            }
                            return null;
                          },
                        ),
                        if (!_resetMode) ...[
                          const SizedBox(height: 16),
                          TextFormField(
                            key: const Key('login_password_field'),
                            controller: _passwordController,
                            obscureText: true,
                            autofillHints: const [AutofillHints.password],
                            decoration: const InputDecoration(
                              labelText: 'Password',
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) {
                              if ((value ?? '').isEmpty) {
                                return 'Enter your password.';
                              }
                              return null;
                            },
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            style: const TextStyle(
                              color: ParivartanColors.errorRed,
                            ),
                          ),
                        ],
                        if (_message != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _message!,
                            style: const TextStyle(
                              color: ParivartanColors.forestGreen,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: _submitting ? null : _submit,
                          child: Text(
                            _submitting
                                ? 'Please wait…'
                                : _resetMode
                                    ? 'Send Reset Link'
                                    : 'Sign In',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _submitting
                              ? null
                              : () {
                                  setState(() {
                                    _resetMode = !_resetMode;
                                    _error = null;
                                    _message = null;
                                  });
                                },
                          child: Text(
                            _resetMode ? 'Back to sign in' : 'Forgot password?',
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
      ),
    );
  }
}
