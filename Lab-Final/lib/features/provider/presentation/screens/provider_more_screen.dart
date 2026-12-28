import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/auth/account_service.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';

/// Provider Profile / More screen covering Discounts, Availability & Service
/// Areas shortcut, Pricing settings, Notifications, Role switch (demo), Sign Out.
class ProviderMoreScreen extends ConsumerWidget {
  const ProviderMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final user = platform.activeUser;
    if (user == null) return const SizedBox.shrink();

    final profile = platform.providerProfiles
        .where((p) => p.userId == user.id)
        .firstOrNull;
    if (profile == null) return const SizedBox.shrink();

    final myDiscounts =
        platform.discounts.where((d) => d.providerId == user.id).toList();
    final colors = context.fmColors;

    return FixMateAmbientBackdrop(
      child: SafeArea(
        bottom: false,
        child: FixMateResponsiveContainer(
          maxWidth: 680,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              FixMateSpacing.lg,
              FixMateSpacing.lg,
              FixMateSpacing.lg,
              116,
            ),
            children: [
              Text(
                'Profile & Tools',
                style: context.textTheme.headlineMedium?.copyWith(
                  color: colors.secondary,
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateHeroCard(
                padding: const EdgeInsets.all(FixMateSpacing.lg),
                child: Row(
                  children: [
                    FixMateAvatar(
                      initials: profile.initials,
                      size: 54,
                    ),
                    const SizedBox(width: FixMateSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.displayName,
                            style: context.textTheme.titleMedium
                                ?.copyWith(color: Colors.white),
                          ),
                          Text(
                            'Starting ${formatPkr(profile.startingChargePkr)} • Visit ${formatPkr(profile.visitFeePkr)}',
                            style: context.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          _openEditProviderSheet(context, ref, user.id),
                      icon: const Icon(Icons.edit_outlined, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.schedule_rounded, color: colors.primary),
                      title: const Text('Weekly Availability & Service Areas'),
                      subtitle: Text(
                        '${profile.serviceAreas.length} areas • ${profile.serviceRadiusKm.round()} km radius',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/provider/availability'),
                    ),
                    const Divider(),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.notifications_none_rounded, color: colors.primary),
                      title: const Text('Notifications'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/provider/notifications'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Discounts & Offers (${myDiscounts.length})',
                            style: context.textTheme.titleSmall,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _openCreateDiscountSheet(
                            context,
                            ref,
                            user.id,
                            profile.categoryId,
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Create'),
                        ),
                      ],
                    ),
                    if (myDiscounts.isEmpty)
                      Text(
                        'No active offers yet.',
                        style: context.textTheme.bodySmall,
                      )
                    else
                      ...myDiscounts.map(
                        (d) => SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(d.title, style: context.textTheme.titleSmall),
                          subtitle: Text(
                            '${d.type == DiscountType.percentage ? '${d.value}% off' : 'Rs. ${d.value} off'} • ${d.reviewStatus.label}',
                          ),
                          value: d.active,
                          onChanged: (v) => store.toggleDiscountActive(d.id, v),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Column(
                  children: [
                    if (!ref.watch(firebaseModeProvider)) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.swap_horiz_rounded, color: colors.accentDark),
                      title: const Text('Switch to Customer Demo'),
                      subtitle: const Text('Preview Ahmed Khan (Demo Mode)'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        store.signInAsDemoRole(UserRole.customer);
                        context.go('/customer');
                      },
                    ),
                    const Divider(),
                    ],
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.logout_rounded, color: colors.error),
                      title: Text(
                        'Sign Out',
                        style: TextStyle(color: colors.error),
                      ),
                      onTap: () async {
                        await ref.read(accountServiceProvider).signOut();
                        if (context.mounted) context.go('/');
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openEditProviderSheet(
    BuildContext context,
    WidgetRef ref,
    String providerId,
  ) {
    final p = ref
        .read(fixMateStoreProvider)
        .providerProfiles
        .firstWhere((x) => x.userId == providerId);
    final nameCtrl = TextEditingController(text: p.displayName);
    final descCtrl = TextEditingController(text: p.description);
    final skillsCtrl = TextEditingController(text: p.skills.join(', '));
    final expCtrl = TextEditingController(text: '${p.experienceYears}');
    final startCtrl = TextEditingController(text: '${p.startingChargePkr}');
    final visitCtrl = TextEditingController(text: '${p.visitFeePkr}');
    final extraCtrl = TextEditingController(text: p.additionalWorkNote);

    showFixMateGlassSheet<void>(
      context: context,
      title: 'Edit Professional Profile',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FixMateTextField(label: 'Display Name', controller: nameCtrl),
          const SizedBox(height: 10),
          FixMateTextField(
            label: 'Skills (comma-separated)',
            controller: skillsCtrl,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FixMateTextField(
                  label: 'Experience (yrs)',
                  controller: expCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FixMateTextField(
                  label: 'Starting (Rs.)',
                  controller: startCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FixMateTextField(
                  label: 'Visit (Rs.)',
                  controller: visitCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FixMateTextField(
            label: 'Description',
            controller: descCtrl,
            maxLines: 3,
          ),
          const SizedBox(height: 10),
          FixMateTextField(
            label: 'Additional Work Explanation',
            controller: extraCtrl,
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          FixMateButton(
            label: 'Save Profile',
            expanded: true,
            onPressed: () {
              ref.read(fixMateStoreProvider.notifier).updateProviderProfile(
                    providerId: providerId,
                    displayName: nameCtrl.text,
                    description: descCtrl.text,
                    skills: skillsCtrl.text
                        .split(',')
                        .map((s) => s.trim())
                        .where((s) => s.isNotEmpty)
                        .toList(),
                    experienceYears:
                        int.tryParse(expCtrl.text.trim()) ?? p.experienceYears,
                    startingChargePkr:
                        int.tryParse(startCtrl.text.trim()) ?? p.startingChargePkr,
                    visitFeePkr:
                        int.tryParse(visitCtrl.text.trim()) ?? p.visitFeePkr,
                    additionalWorkNote: extraCtrl.text,
                    maxAdvanceBookingDays: p.maxAdvanceBookingDays,
                  );
              Navigator.of(ctx).pop();
              showFixMateSnack(context, 'Provider profile updated.');
            },
          ),
        ],
      ),
    );
  }

  void _openCreateDiscountSheet(
    BuildContext context,
    WidgetRef ref,
    String providerId,
    dynamic categoryId,
  ) {
    final titleCtrl = TextEditingController();
    final valueCtrl = TextEditingController(text: '10');
    DiscountType type = DiscountType.percentage;

    showFixMateGlassSheet<void>(
      context: context,
      title: 'Create Discount Offer',
      subtitle: 'Admin review is supported for all published offers.',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FixMateTextField(
              label: 'Offer Title',
              hintText: 'e.g. Seasonal Tune-up Offer',
              controller: titleCtrl,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: DiscountType.values
                  .map(
                    (t) => FixMateFilterChip(
                      label: t.label,
                      selected: type == t,
                      onTap: () => setSheet(() => type = t),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            FixMateTextField(
              label: type == DiscountType.percentage
                  ? 'Percent Off (1–80%)'
                  : 'Fixed Discount (PKR)',
              controller: valueCtrl,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            FixMateButton(
              label: 'Publish Discount (Pending Review)',
              expanded: true,
              onPressed: () {
                final res = ref.read(fixMateStoreProvider.notifier).createDiscount(
                      providerId: providerId,
                      categoryId: categoryId,
                      title: titleCtrl.text,
                      type: type,
                      value: int.tryParse(valueCtrl.text.trim()) ?? 0,
                      startAt: DateTime.now(),
                      endAt: DateTime.now().add(const Duration(days: 14)),
                    );
                if (res.isOk) {
                  Navigator.of(ctx).pop();
                  showFixMateSnack(
                    context,
                    'Discount created & sent for review.',
                  );
                } else {
                  showFixMateSnack(ctx, res.failure!.message, isError: true);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
