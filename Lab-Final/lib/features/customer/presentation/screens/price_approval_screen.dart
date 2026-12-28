import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../domain/services/business_rules.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';

/// Price Proposal Approval screen matching reference screen 7 (PDF Page 2).
/// Never allows unilateral price finalization; keeps timestamped history.
class PriceApprovalScreen extends ConsumerWidget {
  const PriceApprovalScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final user = platform.activeUser;
    final booking = platform.bookings
        .where((b) => b.id == bookingId)
        .firstOrNull;
    final proposals =
        platform.priceProposals.where((p) => p.bookingId == bookingId).toList()
          ..sort((a, b) => b.proposedAt.compareTo(a.proposedAt));

    if (booking == null ||
        user == null ||
        user.role != UserRole.customer ||
        !BookingRules.canViewBooking(
          viewerId: user.id,
          viewerRole: user.role,
          booking: booking,
        )) {
      return Scaffold(
        appBar: const FixMateAppBar(title: Text('Price Approval')),
        body: const Center(
          child: FixMateErrorState(
            title: 'Not Found',
            message: 'This booking is unavailable or not accessible to this account.',
          ),
        ),
      );
    }

    final latest = proposals.firstOrNull;
    final colors = context.fmColors;

    return Scaffold(
      appBar: FixMateAppBar(
        glass: true,
        title: const Text('Price Approval'),
        subtitle: Text('#${booking.bookingCode} • ${booking.providerName}'),
      ),
      body: FixMateAmbientBackdrop(
        child: FixMateResponsiveContainer(
          maxWidth: 640,
          child: ListView(
            padding: const EdgeInsets.all(FixMateSpacing.lg),
            children: [
              if (latest == null)
                const FixMateEmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No Price Proposal Yet',
                  message: 'Once the provider sends an itemized final quote, you can review and approve or decline it here.',
                )
              else ...[
                FixMateCard(
                  padding: const EdgeInsets.all(FixMateSpacing.xl),
                  child: Column(
                    children: [
                      Text(
                        'Proposed Price',
                        style: context.textTheme.labelMedium,
                      ),
                      Text(
                        'by ${booking.providerName}',
                        style: context.textTheme.bodySmall,
                      ),
                      const SizedBox(height: FixMateSpacing.sm),
                      Text(
                        formatPkr(latest.totalPkr),
                        style: context.textTheme.displaySmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: FixMateSpacing.xs),
                      FixMateStatusBadge(
                        label: latest.status.label,
                        tone: switch (latest.status) {
                          ProposalStatus.pending => FixMateBadgeTone.warning,
                          ProposalStatus.accepted => FixMateBadgeTone.emerald,
                          ProposalStatus.rejected => FixMateBadgeTone.error,
                          ProposalStatus.superseded => FixMateBadgeTone.neutral,
                        },
                      ),
                      const Divider(height: 28),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Price Breakdown',
                          style: context.textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(height: FixMateSpacing.sm),
                      _PriceRow(
                        'Service Visit',
                        formatPkr(latest.serviceVisitPkr),
                      ),
                      _PriceRow('Work & Labor', formatPkr(latest.laborWorkPkr)),
                      if (latest.travelChargePkr > 0)
                        _PriceRow(
                          'Travel Charge',
                          formatPkr(latest.travelChargePkr),
                        ),
                      if (latest.discountAmountPkr > 0)
                        _PriceRow(
                          'Discount',
                          '-${formatPkr(latest.discountAmountPkr)}',
                        ),
                      const Divider(height: 22),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total Amount',
                            style: context.textTheme.titleMedium,
                          ),
                          Text(
                            formatPkr(latest.totalPkr),
                            style: context.textTheme.titleLarge?.copyWith(
                              color: colors.secondary,
                            ),
                          ),
                        ],
                      ),
                      if (latest.note.isNotEmpty) ...[
                        const SizedBox(height: FixMateSpacing.md),
                        FixMateDisclaimerBanner(
                          icon: Icons.notes_rounded,
                          title: 'Provider Note',
                          message: latest.note,
                          tone: FixMateBannerTone.info,
                        ),
                      ],
                      if (latest.status == ProposalStatus.pending &&
                          booking.customerId == user.id) ...[
                        const SizedBox(height: FixMateSpacing.xl),
                        FixMateButton(
                          label: 'Approve Final Price',
                          size: FixMateButtonSize.lg,
                          expanded: true,
                          icon: Icons.check_circle_outline_rounded,
                          onPressed: () {
                            final res = store.respondToPriceProposal(
                              proposalId: latest.id,
                              customerId: user.id,
                              approve: true,
                            );
                            showFixMateSnack(
                              context,
                              res.isOk
                                  ? 'Price approved! You pay after service completion.'
                                  : res.failure!.message,
                              isError: res.isError,
                            );
                          },
                        ),
                        const SizedBox(height: FixMateSpacing.sm),
                        Center(
                          child: Text(
                            'or',
                            style: context.textTheme.labelSmall,
                          ),
                        ),
                        const SizedBox(height: FixMateSpacing.sm),
                        FixMateButton(
                          label: 'Decline Price',
                          variant: FixMateButtonVariant.secondary,
                          size: FixMateButtonSize.md,
                          expanded: true,
                          onPressed: () {
                            final res = store.respondToPriceProposal(
                              proposalId: latest.id,
                              customerId: user.id,
                              approve: false,
                            );
                            showFixMateSnack(
                              context,
                              res.isOk
                                  ? 'Proposal declined and logged.'
                                  : res.failure!.message,
                              isError: res.isError,
                            );
                          },
                        ),
                      ],
                      const SizedBox(height: FixMateSpacing.md),
                      Text(
                        'You will pay after the service is completed. Digital gateway payments remain disabled until server webhook verification is configured.',
                        textAlign: TextAlign.center,
                        style: context.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: FixMateSpacing.lg),
                Text(
                  'Proposal Audit History (${proposals.length})',
                  style: context.textTheme.titleMedium,
                ),
                const SizedBox(height: FixMateSpacing.sm),
                ...proposals.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FixMateCard(
                      padding: const EdgeInsets.all(FixMateSpacing.md),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  formatPkr(p.totalPkr),
                                  style: context.textTheme.titleSmall,
                                ),
                                Text(
                                  'Proposed ${formatDateTime(p.proposedAt)}'
                                  '${p.respondedAt != null ? ' • Responded ${formatTime(p.respondedAt!)}' : ''}',
                                  style: context.textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                          FixMateStatusBadge(
                            label: p.status.label,
                            tone: switch (p.status) {
                              ProposalStatus.pending =>
                                FixMateBadgeTone.warning,
                              ProposalStatus.accepted =>
                                FixMateBadgeTone.emerald,
                              ProposalStatus.rejected => FixMateBadgeTone.error,
                              ProposalStatus.superseded =>
                                FixMateBadgeTone.neutral,
                            },
                            compact: true,
                          ),
                        ],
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

class _PriceRow extends StatelessWidget {
  const _PriceRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: context.textTheme.bodyMedium),
          Text(value, style: context.textTheme.titleSmall),
        ],
      ),
    );
  }
}
