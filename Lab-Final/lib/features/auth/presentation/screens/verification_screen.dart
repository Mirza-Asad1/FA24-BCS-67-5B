import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/auth/account_service.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/ui_helpers.dart';

/// Email verification screen. Accounts activate as soon as the email is
/// verified (Brief §3). Demo Mode only simulates the emailed link.
class VerificationScreen extends ConsumerStatefulWidget {
  const VerificationScreen({super.key});

  @override
  ConsumerState<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends ConsumerState<VerificationScreen> {
  bool _busy = false;

  /// Runs one account request at a time and returns its result, or null when
  /// another request is running or the screen has closed.
  Future<ActionResult<T>?> _run<T>(
    Future<ActionResult<T>> Function(AccountService accounts) action,
  ) async {
    if (_busy) return null;
    setState(() => _busy = true);
    final res = await action(ref.read(accountServiceProvider));
    if (!mounted) return null;
    setState(() => _busy = false);
    return res;
  }

  Future<void> _runAndShow(
    Future<ActionResult<String>> Function(AccountService accounts) action,
  ) async {
    final res = await _run(action);
    if (res == null || !mounted) return;
    showFixMateSnack(context, res.value ?? res.failure!.message);
  }

  Future<void> _checkEmail(String successMessage) async {
    final res = await _run((a) => a.refreshEmailVerification());
    if (res == null || !mounted) return;
    showFixMateSnack(context, res.failure?.message ?? successMessage);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(fixMateStoreProvider).activeUser;
    final firebaseMode = ref.watch(firebaseModeProvider);
    final colors = context.fmColors;
    final emailProblem = ref
        .watch(accountServiceProvider)
        .verificationEmailProblem;

    if (user == null) {
      return Scaffold(
        body: Center(
          child: FixMateButton(
            label: 'Back to Welcome',
            onPressed: () => context.go('/'),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: FixMateAppBar(
        glass: true,
        title: const Text('Verify Your Email'),
        actions: [
          TextButton(
            onPressed: () async {
              await ref.read(accountServiceProvider).signOut();
              if (context.mounted) context.go('/');
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
      body: FixMateAmbientBackdrop(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(FixMateSpacing.xl),
              children: [
                FixMateDisclaimerBanner(
                  icon: Icons.verified_user_outlined,
                  title: firebaseMode
                      ? 'Verify to Activate Your Account'
                      : 'Demo Verification Flow',
                  message: firebaseMode
                      ? 'Open the link we emailed you, then come back and tap the button below. The email comes from a "noreply" address and often lands in Spam.'
                      : 'Demo Mode does not send emails. Tap the button below to simulate opening the link.',
                  tone: FixMateBannerTone.info,
                ),
                if (emailProblem != null && !user.emailVerified) ...[
                  const SizedBox(height: FixMateSpacing.md),
                  FixMateDisclaimerBanner(
                    icon: Icons.error_outline_rounded,
                    title: 'The Email Was Not Sent',
                    message: '$emailProblem Then tap Resend Email.',
                    tone: FixMateBannerTone.error,
                  ),
                ],
                const SizedBox(height: FixMateSpacing.lg),
                FixMateCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            user.emailVerified
                                ? Icons.check_circle_rounded
                                : Icons.mail_outline_rounded,
                            color: user.emailVerified
                                ? colors.success
                                : colors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Email Verification',
                                  style: context.textTheme.titleSmall,
                                ),
                                Text(
                                  user.email,
                                  style: context.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          FixMateStatusBadge(
                            label: user.emailVerified ? 'Verified' : 'Pending',
                            tone: user.emailVerified
                                ? FixMateBadgeTone.emerald
                                : FixMateBadgeTone.warning,
                            compact: true,
                          ),
                        ],
                      ),
                      if (!user.emailVerified) ...[
                        const SizedBox(height: FixMateSpacing.md),
                        FixMateButton(
                          label: firebaseMode
                              ? 'I Have Opened the Link'
                              : 'Simulate Email Verification Link',
                          variant: FixMateButtonVariant.secondary,
                          size: FixMateButtonSize.sm,
                          onPressed: () => _checkEmail(
                            firebaseMode
                                ? 'Email verified.'
                                : 'Email verified (Demo Mode).',
                          ),
                        ),
                        if (firebaseMode)
                          TextButton(
                            onPressed: () =>
                                _runAndShow((a) => a.sendEmailVerification()),
                            child: const Text('Resend Email'),
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: FixMateSpacing.xl),
                FixMateButton(
                  label: user.isFullyVerified
                      ? 'Enter ${user.role.label} Dashboard'
                      : 'Verify Your Email First',
                  expanded: true,
                  size: FixMateButtonSize.lg,
                  onPressed: user.isFullyVerified
                      ? () => context.go(
                            user.role == UserRole.provider
                                ? '/provider'
                                : '/customer',
                          )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
