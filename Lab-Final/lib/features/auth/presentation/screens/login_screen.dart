import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../data/auth/account_service.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/entities/entities.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/ui_helpers.dart';

/// Email & Password login, plus Google where the account service supports it.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) return;
    await _signInWith(
      (accounts) => accounts.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      ),
    );
  }

  Future<void> _signInWith(
    Future<ActionResult<AppUser?>> Function(AccountService accounts) signIn,
  ) async {
    if (_busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    final accounts = ref.read(accountServiceProvider);
    final res = await signIn(accounts);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = res.failure?.message;
    });
    if (res.isError) return;
    final user = res.value;
    if (user == null) {
      // First time with this Google account: choose a role and add details.
      context.go('/register');
      return;
    }
    if (user.role == UserRole.admin) {
      setState(
        () => _error =
            'Admin accounts sign in using the dedicated Admin web console.',
      );
      await accounts.signOut();
      return;
    }
    if (!user.isFullyVerified) {
      context.go('/verify');
      return;
    }
    context.go(user.role == UserRole.provider ? '/provider' : '/customer');
  }

  void _openForgotPassword() {
    final firebaseMode = ref.read(firebaseModeProvider);
    final resetCtrl = TextEditingController(text: _emailController.text);
    showFixMateGlassSheet<void>(
      context: context,
      title: 'Reset Password',
      subtitle: 'Enter your registered email to receive recovery instructions.',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FixMateTextField(
            label: 'Email Address',
            hintText: 'name@example.com',
            controller: resetCtrl,
            keyboardType: TextInputType.emailAddress,
            prefixIcon: Icons.email_outlined,
          ),
          const SizedBox(height: FixMateSpacing.md),
          if (!firebaseMode) ...[
            const FixMateDisclaimerBanner(
              icon: Icons.info_outline_rounded,
              title: 'Demo Auth Recovery',
              message:
                  'Live email password recovery activates once Firebase Authentication is connected. In Demo Mode, sample passwords are listed on this screen.',
              tone: FixMateBannerTone.info,
            ),
            const SizedBox(height: FixMateSpacing.lg),
          ],
          FixMateButton(
            label: 'Send Recovery Link',
            expanded: true,
            onPressed: () async {
              final accounts = ref.read(accountServiceProvider);
              Navigator.of(ctx).pop();
              final res = await accounts.sendPasswordReset(resetCtrl.text);
              if (!mounted) return;
              showFixMateSnack(context, res.value ?? res.failure!.message);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    final firebaseMode = ref.watch(firebaseModeProvider);
    final googleAvailable = ref
        .watch(accountServiceProvider)
        .googleSignInAvailable;

    return Scaffold(
      body: FixMateAmbientBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ListView(
                padding: const EdgeInsets.all(FixMateSpacing.xl),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FixMateCircleIconButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      tooltip: 'Back',
                      onPressed: () =>
                          context.canPop() ? context.pop() : context.go('/'),
                    ),
                  ),
                  const SizedBox(height: FixMateSpacing.lg),
                  const FixMateBrandLockup(
                    logoSize: 40,
                    tagline: 'Sign in to your account',
                  ),
                  const SizedBox(height: FixMateSpacing.xxl),
                  Text(
                    'Welcome Back',
                    style: context.textTheme.headlineMedium?.copyWith(
                      color: colors.secondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sign in as a Customer or Service Provider using your email and password.',
                    style: context.textTheme.bodySmall,
                  ),
                  const SizedBox(height: FixMateSpacing.xl),
                  FixMateCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FixMateTextField(
                            label: 'Email Address',
                            hintText: 'ahmed@fixmate.demo',
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            prefixIcon: Icons.email_outlined,
                            validator: (v) {
                              if (v == null || !v.contains('@')) {
                                return 'Enter a valid email address.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          FixMateTextField(
                            label: 'Password',
                            hintText: 'Enter your password',
                            controller: _passwordController,
                            obscureText: _obscure,
                            prefixIcon: Icons.lock_outline_rounded,
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: colors.textMuted,
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.length < 6) {
                                return 'Password must be at least 6 characters.';
                              }
                              return null;
                            },
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _openForgotPassword,
                              child: const Text('Forgot Password?'),
                            ),
                          ),
                          if (_error != null) ...[
                            FixMateDisclaimerBanner(
                              icon: Icons.error_outline_rounded,
                              title: 'Sign-in Failed',
                              message: _error!,
                              tone: FixMateBannerTone.error,
                            ),
                            const SizedBox(height: FixMateSpacing.md),
                          ],
                          FixMateButton(
                            label: 'Sign In',
                            expanded: true,
                            size: FixMateButtonSize.lg,
                            isLoading: _busy,
                            onPressed: _submit,
                          ),
                          if (googleAvailable) ...[
                            const SizedBox(height: FixMateSpacing.md),
                            FixMateButton(
                              key: const Key('googleSignInButton'),
                              label: 'Continue with Google',
                              variant: FixMateButtonVariant.secondary,
                              size: FixMateButtonSize.lg,
                              expanded: true,
                              onPressed: _busy
                                  ? null
                                  : () => _signInWith(
                                      (accounts) => accounts.signInWithGoogle(),
                                    ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: FixMateSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'New to FixMate?',
                        style: context.textTheme.bodySmall,
                      ),
                      TextButton(
                        onPressed: () => context.go('/register'),
                        child: const Text('Create Account'),
                      ),
                    ],
                  ),
                  const SizedBox(height: FixMateSpacing.md),
                  if (!firebaseMode)
                    FixMateDisclaimerBanner(
                      icon: Icons.key_outlined,
                      title: 'Local Demo Accounts (Password: Demo@123)',
                      message:
                          'Customer: ahmed@fixmate.demo\nProvider: ali@fixmate.demo',
                      tone: FixMateBannerTone.info,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
