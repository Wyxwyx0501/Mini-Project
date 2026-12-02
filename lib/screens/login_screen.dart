import 'package:flutter/material.dart';

import '../models/user_role.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/role_wheel.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.authService,
    required this.onSignedIn,
  });

  final AuthService authService;
  final ValueChanged<AuthSession> onSignedIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  UserRole _role = UserRole.participant;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _accountError;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _accountError = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    AuthSession? session;
    String? errorMessage;
    try {
      session = await widget.authService.signIn(
        username: _usernameController.text,
        password: _passwordController.text,
        expectedRole: _role,
      );
    } on AuthServiceException catch (error) {
      errorMessage = error.userMessage;
    } catch (_) {
      errorMessage = 'Unable to sign in. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _accountError = errorMessage;
    });
    if (errorMessage != null) return;
    if (session == null) {
      setState(() => _accountError = 'Incorrect account or password.');
      return;
    }
    widget.onSignedIn(session);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0875D1), Color(0xFF073B8A)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned(
              top: -120,
              right: -100,
              child: _BackgroundOrb(size: 360, opacity: 0.09),
            ),
            const Positioned(
              bottom: -160,
              left: -110,
              child: _BackgroundOrb(size: 420, opacity: 0.07),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 36,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(38, 36, 38, 30),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x33001D4D),
                            blurRadius: 42,
                            offset: Offset(0, 18),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F2FF),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: const Icon(
                                Icons.celebration_outlined,
                                color: AppColors.blue,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text(
                              'Welcome to Campus Activities',
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontSize: 28),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Sign in to discover, organize, and support campus events.',
                              style: TextStyle(
                                color: AppColors.muted,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 28),
                            const Text(
                              'Choose your role',
                              style: TextStyle(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            RoleWheel(
                              value: _role,
                              onChanged: (value) => setState(() {
                                _role = value;
                                _accountError = null;
                              }),
                            ),
                            const SizedBox(height: 20),
                            TextFormField(
                              key: const Key('username-field'),
                              controller: _usernameController,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.username],
                              decoration: const InputDecoration(
                                labelText: 'Username',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Enter your username.'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              key: const Key('password-field'),
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              obscuringCharacter: '*',
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              onFieldSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (value) =>
                                  value == null || value.isEmpty
                                  ? 'Enter your password.'
                                  : null,
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 180),
                              child: _accountError == null
                                  ? const SizedBox(height: 20)
                                  : Padding(
                                      padding: const EdgeInsets.only(
                                        top: 12,
                                        bottom: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.error_outline,
                                            size: 18,
                                            color: AppColors.red,
                                          ),
                                          const SizedBox(width: 7),
                                          Expanded(
                                            child: Text(
                                              _accountError!,
                                              style: const TextStyle(
                                                color: AppColors.red,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                            FilledButton(
                              key: const Key('sign-in-button'),
                              onPressed: _isSubmitting ? null : _submit,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(52),
                              ),
                              child: _isSubmitting
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Sign in'),
                            ),
                            const SizedBox(height: 17),
                            const Text(
                              'Your account role must match the selected role.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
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
          ],
        ),
      ),
    );
  }
}

class _BackgroundOrb extends StatelessWidget {
  const _BackgroundOrb({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacity),
      ),
    );
  }
}
