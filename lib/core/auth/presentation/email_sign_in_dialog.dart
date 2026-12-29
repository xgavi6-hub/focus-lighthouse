import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/auth/auth_provider.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';

/// Full-screen page for email sign-in and account creation.
class EmailSignInPage extends ConsumerStatefulWidget {
  const EmailSignInPage({super.key});

  @override
  ConsumerState<EmailSignInPage> createState() => _EmailSignInPageState();
}

class _EmailSignInPageState extends ConsumerState<EmailSignInPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSignUp = false;
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final loc = ref.read(appLocalizationsProvider);
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.pleaseFillAllFields)),
      );
      return;
    }

    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.passwordMinLength)),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final auth = ref.read(authServiceProvider);
      if (_isSignUp) {
        await auth.createAccountWithEmail(email: email, password: password);
      } else {
        await auth.signInWithEmail(email: email, password: password);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        final code = e is AuthException ? e.code : null;
        if (code == 'email_exists' || code == 'user_already_exists') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(loc.emailAlreadyRegistered),
              duration: const Duration(seconds: 4),
            ),
          );
          setState(() => _isSignUp = false);
        } else if (code == 'invalid_credentials' || code == 'user_not_found') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(loc.invalidEmailOrPassword)),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_isSignUp ? loc.signUpFailed : loc.signInFailed)),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isSignUp ? loc.createAccount : loc.signInWithEmailTitle),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),
              Icon(
                Icons.email_outlined,
                size: 64,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 32),

              // Email field
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: loc.emailLabel,
                  hintText: loc.emailHint,
                  prefixIcon: const Icon(Icons.email_outlined),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),

              // Password field
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: loc.passwordLabel,
                  prefixIcon: const Icon(Icons.lock_outlined),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Submit button
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _isLoading ? null : _submit,
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isSignUp ? loc.createAccount : loc.signIn),
                ),
              ),
              const SizedBox(height: 16),

              // Toggle sign-up / sign-in
              TextButton(
                onPressed: () =>
                    setState(() => _isSignUp = !_isSignUp),
                child: Text(
                  _isSignUp
                      ? loc.alreadyHaveAccount
                      : loc.dontHaveAccount,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
