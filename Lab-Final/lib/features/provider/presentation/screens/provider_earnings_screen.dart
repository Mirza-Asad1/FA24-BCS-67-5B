import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';

/// Earnings, Payment History, Receipts & Portfolio screen matching reference
/// Provider screen 6 (PDF Page 2).
class ProviderEarningsScreen extends ConsumerStatefulWidget {
  const ProviderEarningsScreen({super.key});

  @override
  ConsumerState<ProviderEarningsScreen> createState() =>
      _ProviderEarningsScreenState();
}

class _ProviderEarningsScreenState
    extends ConsumerState<ProviderEarningsScreen> {
  int _tab = 0; // 0: Earnings, 1: Payments, 2: Portfolio

  void _openAddPortfolioSheet(
    BuildContext context,
    String providerId,
    ServiceCategoryId categoryId,
  ) {
    final titleCtrl = TextEditingController();
    final captionCtrl = TextEditingController();
    final themeKey = switch (categoryId) {
      ServiceCategoryId.plumber => 'plumbing',
      ServiceCategoryId.acTechnician => 'ac',
      ServiceCategoryId.carpenter => 'carpentry',
      _ => 'electrical',
    };

    showFixMateGlassSheet<void>(
      context: context,
      title: 'Add Portfolio Item',
      subtitle: 'Clearly labeled provider-submitted work (Admin review supported)',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FixMateTextField(
            label: 'Work Title',
            hintText: 'e.g. Clean Inverter AC Fitting',
            controller: titleCtrl,
          ),
          const SizedBox(height: FixMateSpacing.md),
          FixMateTextField(
            label: 'Short Description',
            hintText: 'Describe the repair completed',
            controller: captionCtrl,
            maxLines: 3,
          ),
          const SizedBox(height: FixMateSpacing.lg),
          FixMateButton(
            label: 'Save to Portfolio',
            expanded: true,
            onPressed: () {
              final res = ref.read(fixMateStoreProvider.notifier).addPortfolioItem(
                    providerId: providerId,
                    title: titleCtrl.text,
                    caption: captionCtrl.text,
                    themeKey: themeKey,
                  );
              if (res.isOk) {
                Navigator.of(ctx).pop();
                showFixMateSnack(
                  context,
                  'Added! Submitted for Admin moderation.',
                );
              } else {
                showFixMateSnack(ctx, res.failure!.message, isError: true);
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final user = platform.activeUser;
    if (user == null) return const SizedBox.shrink();

    final profile = platform.providerProfiles
        .where((p) => p.userId == user.id)
        .firstOrNull;
    if (profile == null) return const SizedBox.shrink();

    final now = DateTime.now();
    final myPayments = platform.payments
        .where((p) => p.payeeId == user.id)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final daily = myPayments
        .where(
          (p) =>
              p.createdAt.year == now.year &&
              p.createdAt.month == now.month &&
              p.createdAt.day == now.day,
        )
        .fold<int>(0, (s, p) => s + p.amountPkr);
    final weekly = myPayments
        .where((p) => now.difference(p.createdAt).inDays <= 7)
        .fold<int>(0, (s, p) => s + p.amountPkr);
    final monthly = myPayments
        .where((p) => p.createdAt.year == now.year && p.createdAt.month == now.month)
        .fold<int>(0, (s, p) => s + p.amountPkr);
    final cashTotal = myPayments
        .where((p) => p.method == PaymentMethod.cash)
        .fold<int>(0, (s, p) => s + p.amountPkr);
    final digitalTotal = myPayments
        .where((p) => p.method == PaymentMethod.digital)
        .fold<int>(0, (s, p) => s + p.amountPkr);

    final myPortfolio = platform.portfolioItems
        .where((item) => item.providerId == user.id)
        .toList();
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
                'Earnings & Portfolio',
                style: context.textTheme.headlineMedium?.copyWith(
                  color: colors.secondary,
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FixMateFilterChip(
                    label: 'Earnings',
                    selected: _tab == 0,
                    onTap: () => setState(() => _tab = 0),
                  ),
                  FixMateFilterChip(
                    label: 'Payments (${myPayments.length})',
                    selected: _tab == 1,
                    onTap: () => setState(() => _tab = 1),
                  ),
                  FixMateFilterChip(
                    label: 'Portfolio (${myPortfolio.length})',
                    selected: _tab == 2,
                    onTap: () => setState(() => _tab = 2),
                  ),
                ],
              ),
              const SizedBox(height: FixMateSpacing.lg),
              if (_tab == 0) ...[
                FixMateHeroCard(
                  padding: const EdgeInsets.all(FixMateSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Earnings (This Month)',
                        style: context.textTheme.labelMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        formatPkr(monthly),
                        style: context.textTheme.displaySmall?.copyWith(
                          color: FixMatePalette.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _MiniWhite('Today', formatPkr(daily)),
                          ),
                          Expanded(
                            child: _MiniWhite('Last 7 Days', formatPkr(weekly)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: FixMateSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: FixMateCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Cash Received', style: context.textTheme.labelSmall),
                            const SizedBox(height: 4),
                            Text(
                              formatPkr(cashTotal),
                              style: context.textTheme.titleLarge?.copyWith(
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: FixMateSpacing.md),
                    Expanded(
                      child: FixMateCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Digital (Verified)',
                              style: context.textTheme.labelSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formatPkr(digitalTotal),
                              style: context.textTheme.titleLarge,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: FixMateSpacing.md),
                FixMateButton(
                  label: 'Manage Portfolio',
                  icon: Icons.photo_library_outlined,
                  variant: FixMateButtonVariant.secondary,
                  expanded: true,
                  onPressed: () => setState(() => _tab = 2),
                ),
              ] else if (_tab == 1) ...[
                if (myPayments.isEmpty)
                  const FixMateEmptyState(
                    icon: Icons.payments_outlined,
                    title: 'No Payments Yet',
                    message: 'Recorded cash receipts appear here.',
                  )
                else
                  ...myPayments.map((p) {
                    final receipt = platform.receipts
                        .where((r) => r.paymentId == p.id)
                        .firstOrNull;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: FixMateSpacing.sm),
                      child: FixMateCard(
                        onTap: receipt == null
                            ? null
                            : () => showReceiptViewerSheet(
                                  context,
                                  receipt: receipt,
                                ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '#${p.bookingCode} • ${p.payerName}',
                                    style: context.textTheme.titleSmall,
                                  ),
                                  Text(
                                    '${formatDateShort(p.createdAt)} • ${p.method.label}',
                                    style: context.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  formatPkr(p.amountPkr),
                                  style: context.textTheme.titleSmall?.copyWith(
                                    color: colors.primary,
                                  ),
                                ),
                                FixMateStatusBadge(
                                  label: p.status.label,
                                  tone: FixMateBadgeTone.emerald,
                                  compact: true,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ] else ...[
                const FixMateDisclaimerBanner(
                  icon: Icons.info_outline_rounded,
                  title: 'Provider-Submitted Images',
                  message:
                      'Portfolio entries showcase your own work and are labeled as provider-submitted, not independently verified credentials.',
                  tone: FixMateBannerTone.info,
                ),
                const SizedBox(height: FixMateSpacing.md),
                FixMateButton(
                  label: 'Add Work Sample',
                  icon: Icons.add_photo_alternate_outlined,
                  expanded: true,
                  onPressed: () => _openAddPortfolioSheet(
                    context,
                    user.id,
                    profile.categoryId,
                  ),
                ),
                const SizedBox(height: FixMateSpacing.md),
                if (myPortfolio.isEmpty)
                  const FixMateEmptyState(
                    icon: Icons.photo_outlined,
                    title: 'No Portfolio Entries',
                    message: 'Add work photos with short descriptions to attract customers.',
                  )
                else
                  ...myPortfolio.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: FixMateSpacing.md),
                      child: PortfolioVisualCard(
                        item: item,
                        onRemove: () => store.removePortfolioItem(
                          providerId: user.id,
                          itemId: item.id,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniWhite extends StatelessWidget {
  const _MiniWhite(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.72),
          ),
        ),
        Text(
          value,
          style: context.textTheme.titleMedium?.copyWith(color: Colors.white),
        ),
      ],
    );
  }
}
