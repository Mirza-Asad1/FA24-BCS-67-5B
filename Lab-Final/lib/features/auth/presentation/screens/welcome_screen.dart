import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';

/// Welcome / Onboarding screen matching the approved reference image
/// (four launch categories, Get Started, Log In, and in demo mode a clearly
/// labeled quick access to both roles).
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.read(fixMateStoreProvider.notifier);
    final firebaseMode = ref.watch(firebaseModeProvider);

    return Scaffold(
      body: FixMateAmbientBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  FixMateSpacing.xl,
                  FixMateSpacing.xl,
                  FixMateSpacing.xl,
                  FixMateSpacing.xxl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: FixMateBrandLockup(
                            logoSize: 46,
                            darkBackground: true,
                            tagline: 'Home Repair Services • Pakistan',
                          ),
                        ),
                        if (!firebaseMode)
                          const FixMateStatusBadge(
                            label: 'Demo Mode',
                            tone: FixMateBadgeTone.gold,
                            compact: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: FixMateSpacing.xl),
                    const Center(child: _CategoryArt()),
                    const SizedBox(height: FixMateSpacing.xl),
                    Text(
                      'Trusted home repair,\none tap away',
                      style: context.textTheme.displaySmall?.copyWith(
                        letterSpacing: -0.9,
                      ),
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    Text(
                      'Electricians, plumbers, AC technicians and carpenters near you.',
                      style: context.textTheme.bodyLarge?.copyWith(
                        color: context.fmColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: FixMateSpacing.xxl),

                    FixMateButton(
                      label: 'Get Started',
                      variant: FixMateButtonVariant.accent,
                      size: FixMateButtonSize.lg,
                      trailingIcon: Icons.arrow_forward_rounded,
                      expanded: true,
                      onPressed: () => context.push('/register'),
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    FixMateButton(
                      label: 'Already have an account? Log In',
                      variant: FixMateButtonVariant.ghost,
                      size: FixMateButtonSize.md,
                      expanded: true,
                      onPressed: () => context.push('/login'),
                    ),
                    const SizedBox(height: FixMateSpacing.xxl),

                    // Clearly labeled quick Demo Access so reviewers can test both mobile roles
                    if (!firebaseMode) ...[
                      Text(
                        'Quick Local Demo Access',
                        style: context.textTheme.labelMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                      const SizedBox(height: FixMateSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: _DemoRoleCard(
                              icon: Icons.person_outline_rounded,
                              title: 'Customer App',
                              subtitle: 'Ahmed Khan (Demo)',
                              onTap: () {
                                store.signInAsDemoRole(UserRole.customer);
                                context.go('/customer');
                              },
                            ),
                          ),
                          const SizedBox(width: FixMateSpacing.md),
                          Expanded(
                            child: _DemoRoleCard(
                              icon: Icons.engineering_outlined,
                              title: 'Provider App',
                              subtitle: 'Ali Electrician (Demo)',
                              onTap: () {
                                store.signInAsDemoRole(UserRole.provider);
                                context.go('/provider');
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: FixMateSpacing.md),
                      Text(
                        'Note: Admin management lives in the separate responsive web console (`lib/main_admin.dart`).',
                        style: context.textTheme.labelSmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.6),
                          height: 1.4,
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
    );
  }
}

/// The four launch categories as tilted glass tiles.
class _CategoryArt extends StatelessWidget {
  const _CategoryArt();

  @override
  Widget build(BuildContext context) {
    // Order of FixMateCategories.initialFour: left, top, size, tilt, tint.
    const tiles = [
      (12.0, 32.0, 124.0, -0.14, Color(0x4DF4C45C)),
      (28.0, 176.0, 108.0, 0.10, Color(0x4D3C9696)),
      (160.0, 4.0, 112.0, 0.12, Color(0x59508CD2)),
      (152.0, 140.0, 136.0, -0.09, Color(0x59BE6948)),
    ];
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 300,
          height: 292,
          child: Stack(
            children: [
              for (final (i, t) in tiles.indexed)
                Positioned(
                  left: t.$1,
                  top: t.$2,
                  child: Transform.rotate(
                    angle: t.$4,
                    child: Container(
                      width: t.$3,
                      height: t.$3,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.alphaBlend(const Color(0x1FFFFFFF), t.$5),
                            t.$5,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(t.$3 * 0.3),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Icon(
                        FixMateCategories.initialFour[i].icon,
                        size: t.$3 * 0.42,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoRoleCard extends StatelessWidget {
  const _DemoRoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      dark: true,
      borderRadius: FixMateRadius.lgAll,
      blurSigma: 10,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: FixMateRadius.lgAll,
          child: Padding(
            padding: const EdgeInsets.all(FixMateSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: FixMatePalette.accent, size: 22),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: context.textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
