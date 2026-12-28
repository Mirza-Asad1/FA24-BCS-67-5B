import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';

/// Customer Bookings, Booking History, Rebook Shortcut, and Receipts view.
class CustomerBookingsScreen extends ConsumerStatefulWidget {
  const CustomerBookingsScreen({super.key});

  @override
  ConsumerState<CustomerBookingsScreen> createState() =>
      _CustomerBookingsScreenState();
}

class _CustomerBookingsScreenState
    extends ConsumerState<CustomerBookingsScreen> {
  int _tab = 0; // 0: Active, 1: History, 2: Receipts

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final user = platform.activeUser;
    if (user == null) return const SizedBox.shrink();

    final myBookings =
        platform.bookings.where((b) => b.customerId == user.id).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final activeBookings = myBookings
        .where((b) => !b.status.isTerminal)
        .toList();
    final historyBookings = myBookings
        .where((b) => b.status.isTerminal)
        .toList();
    final myReceipts = platform.receipts
        .where((r) => myBookings.any((b) => b.id == r.bookingId))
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'My Activity',
                      style: context.textTheme.headlineMedium?.copyWith(
                        color: colors.secondary,
                      ),
                    ),
                  ),
                  if (!ref.watch(firebaseModeProvider))
                    const FixMateStatusBadge(
                      label: 'Demo Data',
                      tone: FixMateBadgeTone.gold,
                      compact: true,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Track live requests, approve prices, view receipts, or rebook.',
                style: context.textTheme.bodySmall,
              ),
              const SizedBox(height: FixMateSpacing.md),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FixMateFilterChip(
                    label: 'Active (${activeBookings.length})',
                    selected: _tab == 0,
                    onTap: () => setState(() => _tab = 0),
                  ),
                  FixMateFilterChip(
                    label: 'History (${historyBookings.length})',
                    selected: _tab == 1,
                    onTap: () => setState(() => _tab = 1),
                  ),
                  FixMateFilterChip(
                    label: 'Receipts (${myReceipts.length})',
                    selected: _tab == 2,
                    onTap: () => setState(() => _tab = 2),
                  ),
                ],
              ),
              const SizedBox(height: FixMateSpacing.lg),
              if (_tab == 0) ...[
                if (activeBookings.isEmpty)
                  FixMateEmptyState(
                    icon: Icons.event_available_outlined,
                    title: 'No Active Bookings',
                    message: 'Discover nearby electricians, plumbers, AC technicians, or carpenters.',
                    actionLabel: 'Browse Providers',
                    onAction: () => context.push('/customer/discover'),
                  )
                else
                  ...activeBookings.map((b) {
                    final hasPendingPrice = platform.priceProposals.any(
                      (p) =>
                          p.bookingId == b.id &&
                          p.status == ProposalStatus.pending,
                    );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: FixMateSpacing.md),
                      child: FixMateCard(
                        onTap: () => context.push('/customer/booking/${b.id}'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '#${b.bookingCode} • ${b.providerName}',
                                    style: context.textTheme.titleMedium,
                                  ),
                                ),
                                FixMateStatusBadge(
                                  label: b.status.label,
                                  tone: bookingStatusTone(b.status),
                                  showDot: true,
                                  compact: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${FixMateCategories.byId(b.categoryId).label} • ${formatDateTime(b.preferredStart)}',
                              style: context.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              b.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.bodyMedium,
                            ),
                            if (hasPendingPrice) ...[
                              const SizedBox(height: FixMateSpacing.sm),
                              FixMateButton(
                                label: 'Review & Approve Price',
                                icon: Icons.receipt_long_rounded,
                                variant: FixMateButtonVariant.accent,
                                size: FixMateButtonSize.sm,
                                onPressed: () => context.push(
                                  '/customer/price-approval/${b.id}',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
              ] else if (_tab == 1) ...[
                if (historyBookings.isEmpty)
                  const FixMateEmptyState(
                    icon: Icons.history_rounded,
                    title: 'No Past Bookings Yet',
                    message: 'Completed and cancelled bookings appear here.',
                  )
                else
                  ...historyBookings.map(
                    (b) => Padding(
                      padding: const EdgeInsets.only(bottom: FixMateSpacing.md),
                      child: FixMateCard(
                        onTap: () => context.push('/customer/booking/${b.id}'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '#${b.bookingCode} • ${b.providerName}',
                                    style: context.textTheme.titleSmall,
                                  ),
                                ),
                                FixMateStatusBadge(
                                  label: b.status.label,
                                  tone: bookingStatusTone(b.status),
                                  compact: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${formatDateShort(b.preferredStart)}'
                              '${b.acceptedPricePkr != null ? ' • ${formatPkr(b.acceptedPricePkr!)}' : ''}',
                              style: context.textTheme.bodySmall,
                            ),
                            const SizedBox(height: FixMateSpacing.sm),
                            FixMateButton(
                              label: 'Rebook',
                              icon: Icons.replay_rounded,
                              variant: FixMateButtonVariant.secondary,
                              size: FixMateButtonSize.sm,
                              onPressed: () => context.push(
                                '/customer/book/${b.providerId}?desc=${Uri.encodeComponent(b.description)}',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ] else ...[
                if (myReceipts.isEmpty)
                  const FixMateEmptyState(
                    icon: Icons.receipt_outlined,
                    title: 'No Receipts Yet',
                    message: 'Issued cash and verified payment receipts appear here.',
                  )
                else
                  ...myReceipts.map((r) {
                    final prop = platform.priceProposals
                        .where(
                          (p) =>
                              p.bookingId == r.bookingId &&
                              p.status == ProposalStatus.accepted,
                        )
                        .firstOrNull;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: FixMateSpacing.sm),
                      child: FixMateCard(
                        onTap: () => showReceiptViewerSheet(
                          context,
                          receipt: r,
                          acceptedProposal: prop,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.receipt_long_rounded,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.receiptNumber,
                                    style: context.textTheme.titleSmall,
                                  ),
                                  Text(
                                    '${r.providerName} • ${formatDateShort(r.issuedAt)}',
                                    style: context.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  formatPkr(r.amountPkr),
                                  style: context.textTheme.titleSmall?.copyWith(
                                    color: colors.primary,
                                  ),
                                ),
                                Text(
                                  r.statusLabel,
                                  style: context.textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
