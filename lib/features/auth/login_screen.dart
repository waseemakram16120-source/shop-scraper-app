import 'package:flutter/material.dart';
import '../../core/routes/app_routes.dart';
import '../../services/supabase_service.dart';

/// Login — fixed for the reported issue ("login does not work"):
/// - Validates email/password before calling Supabase (empty fields used
///   to produce a cryptic error).
/// - Shows Supabase's real reason in plain words via
///   [SupabaseService.friendlyAuthError]: wrong password, unconfirmed
///   email, Supabase not configured.
/// - Show/hide password toggle.
/// - Loading state disables the button (no double-submit).
/// - Session persistence: if a session already exists (Supabase stores it
///   on-device), the screen skips straight to the app.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Session persistence — already signed in? Go straight in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && SupabaseService().isSignedIn) {
        Navigator.pushReplacementNamed(context, AppRoutes.mainShell);
      }
    });
  }

  Future<void> _signIn() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (password.isEmpty) {
      setState(() => _error = 'Enter your password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SupabaseService().signIn(email: email, password: password);
      if (mounted) {
        Navigator.pushReplacementNamed(context, AppRoutes.mainShell);
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final configured = SupabaseService().isConfigured;
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!configured)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                          'Supabase is not configured yet. You can still use the app locally — sign-in and cloud sync need a Supabase URL + anon key (Settings, or --dart-define).'),
                    ),
                  ),
                TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 12),
                TextField(
                    controller: _password,
                    obscureText: !_showPassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        tooltip: _showPassword ? 'Hide password' : 'Show password',
                        icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                    onSubmitted: (_) => _signIn()),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _busy || !configured ? null : _signIn,
                  child: _busy
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('Sign in'),
                ),
                TextButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.register),
                  child: const Text('No account? Create one'),
                ),
                TextButton(
                  onPressed: () => Navigator.pushReplacementNamed(
                      context, AppRoutes.mainShell),
                  child: const Text('Continue without an account (local only)'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
