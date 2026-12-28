import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../domain/services/business_rules.dart';
import '../../../../shared/contact_launcher.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/reschedule_proposal_card.dart';
import '../../../../shared/ui_helpers.dart';

/// Provider Request / Active Booking Detail screen matching reference screen 3.
class ProviderBookingDetailScreen extends ConsumerWidget {
  const ProviderBookingDetailScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final user = platform.activeUser;
    final booking = platform.bookings
        .where((b) => b.id == bookingId)
        .firstOrNull;

    if (booking == null ||
        user == null ||
        user.role != UserRole.provider ||
        !BookingRules.canViewBooking(
          viewerId: user.id,
          viewerRole: user.role,
          booking: booking,
        )) {
      return Scaffold(
        appBar: const FixMateAppBar(title: Text('Request Detail')),
        body: const Center(
          child: FixMateErrorState(
            title: 'Booking Not Found',
            message: 'This booking is unavailable or not accessible to this account.',
          ),
        ),
      );
    }

    final customerUser = platform.users
        .where((u) => u.id == booking.customerId)
        .firstOrNull;
    final receipt = platform.receipts
        .where((r) => r.bookingId == booking.id)
        .firstOrNull;
    final proposals =
        platform.priceProposals.where((p) => p.bookingId == booking.id).toList()
          ..sort((a, b) => b.proposedAt.compareTo(a.proposedAt));
    final latestProposal = proposals.firstOrNull;
    final colors = context.fmColors;

    return Scaffold(
      appBar: FixMateAppBar(
        glass: true,
        title: Text('#${booking.bookingCode}'),
        subtitle: Text(booking.customerName),
      ),
      body: FixMateAmbientBackdrop(
        child: FixMateResponsiveContainer(
          maxWidth: 680,
          child: ListView(
            padding: const EdgeInsets.all(FixMateSpacing.lg),
            children: [
              FixMateCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            booking.customerName,
                            style: context.textTheme.titleLarge,
                          ),
                        ),
                        FixMateStatusBadge(
                          label: booking.status.label,
                          tone: bookingStatusTone(booking.status),
                          showDot: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Requested: ${formatDateTime(booking.preferredStart)} (${booking.durationEstimateMinutes}m)',
                      style: context.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Address: ${booking.addressSnapshot}',
                      style: context.textTheme.bodySmall,
                    ),
                    if (booking.urgent) ...[
                      const SizedBox(height: 8),
                      const FixMateStatusBadge(
                        label: 'Urgent Priority Flag (Non-Emergency)',
                        tone: FixMateBadgeTone.warning,
                        compact: true,
                      ),
                    ],
                    const Divider(height: 24),
                    Text(
                      'Problem Description',
                      style: context.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      booking.description,
                      style: context.textTheme.bodyMedium,
                    ),
                    if (booking.notes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Notes: ${booking.notes}',
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                    if (booking.specialInstructions.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Instructions: ${booking.specialInstructions}',
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),

              if (RescheduleProposalCard.isPending(booking)) ...[
                const SizedBox(height: FixMateSpacing.md),
                RescheduleProposalCard(booking: booking, viewerId: user.id),
              ],

              if (customerUser != null && customerUser.phone.isNotEmpty) ...[
                const SizedBox(height: FixMateSpacing.md),
                FixMateCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: FixMateButton(
                          label: 'Call Customer',
                          icon: Icons.call_rounded,
                          variant: FixMateButtonVariant.secondary,
                          size: FixMateButtonSize.sm,
                          onPressed: () =>
                              ContactLauncherService.launchPhoneCall(
                                customerUser.phone,
                              ),
                        ),
                      ),
                      const SizedBox(width: FixMateSpacing.sm),
                      Expanded(
                        child: FixMateButton(
                          label: 'WhatsApp',
                          icon: Icons.chat_outlined,
                          variant: FixMateButtonVariant.whatsapp,
                          size: FixMateButtonSize.sm,
                          onPressed: () => ContactLauncherService.launchWhatsApp(
                            phone: customerUser.phone,
                            prefilledText:
                                'Hi ${booking.customerName}, regarding FixMate booking #${booking.bookingCode}.',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Booking Actions',
                      style: context.textTheme.titleMedium,
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    if (booking.status ==
                        BookingStatus.pendingProviderResponse) ...[
                      FixMateButton(
                        label: 'Accept Request',
                        size: FixMateButtonSize.lg,
                        expanded: true,
                        onPressed: () {
                          final res = store.acceptBooking(
                            bookingId: booking.id,
                            providerId: user.id,
                          );
                          showFixMateSnack(
                            context,
                            res.isOk
                                ? 'Request confirmed!'
                                : res.failure!.message,
                            isError: res.isError,
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      FixMateButton(
                        label: 'Reject Request',
                        variant: FixMateButtonVariant.destructive,
                        expanded: true,
                        onPressed: () async {
                          final dlg = await showFixMateConfirmDialog(
                            context: context,
                            title: 'Reject Request?',
                            message: 'Reason is sent to the customer.',
                            confirmLabel: 'Reject',
                            destructive: true,
                            requireReason: true,
                          );
                          if (dlg?.confirmed == true && context.mounted) {
                            store.rejectBooking(
                              bookingId: booking.id,
                              providerId: user.id,
                              reason: dlg!.reason,
                            );
                          }
                        },
                      ),
                    ],
                    if (booking.status == BookingStatus.confirmed) ...[
                      FixMateButton(
                        label: 'Mark Arrived (Check-In)',
                        icon: Icons.location_on_rounded,
                        size: FixMateButtonSize.lg,
                        expanded: true,
                        onPressed: () {
                          final res = store.markProviderArrived(
                            bookingId: booking.id,
                            providerId: user.id,
                          );
                          showFixMateSnack(
                            context,
                            res.isOk
                                ? 'Arrival recorded. Customer prompted to confirm.'
                                : res.failure!.message,
                            isError: res.isError,
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (booking.status == BookingStatus.providerArrived ||
                        booking.status == BookingStatus.confirmed) ...[
                      FixMateButton(
                        label: 'Start Service',
                        icon: Icons.play_arrow_rounded,
                        variant: FixMateButtonVariant.secondary,
                        expanded: true,
                        onPressed: () {
                          final res = store.startService(
                            bookingId: booking.id,
                            providerId: user.id,
                          );
                          showFixMateSnack(
                            context,
                            res.isOk
                                ? 'Service started.'
                                : res.failure!.message,
                            isError: res.isError,
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (!booking.status.isTerminal)
                      FixMateButton(
                        label: latestProposal?.status == ProposalStatus.pending
                            ? 'Update Price (${formatPkr(latestProposal!.totalPkr)} pending)'
                            : 'Send Final Price Proposal',
                        icon: Icons.receipt_long_rounded,
                        variant: FixMateButtonVariant.accent,
                        expanded: true,
                        onPressed: () => context.push(
                          '/provider/price-proposal/${booking.id}',
                        ),
                      ),
                    if (booking.status == BookingStatus.inProgress) ...[
                      const SizedBox(height: 8),
                      FixMateButton(
                        label: 'Complete Service',
                        icon: Icons.check_circle_outline_rounded,
                        size: FixMateButtonSize.lg,
                        expanded: true,
                        onPressed: () {
                          final res = store.completeService(
                            bookingId: booking.id,
                            providerId: user.id,
                          );
                          showFixMateSnack(
                            context,
                            res.isOk
                                ? 'Service completed! Record cash receipt once paid.'
                                : res.failure!.message,
                            isError: res.isError,
                          );
                        },
                      ),
                    ],
                    if (booking.acceptedPricePkr != null &&
                        receipt == null) ...[
                      const SizedBox(height: 8),
                      FixMateButton(
                        label:
                            'Record Cash Receipt (${formatPkr(booking.acceptedPricePkr!)})',
                        icon: Icons.payments_outlined,
                        expanded: true,
                        onPressed: () {
                          final res = store.recordCashPayment(
                            bookingId: booking.id,
                            providerId: user.id,
                          );
                          showFixMateSnack(
                            context,
                            res.isOk
                                ? 'Cash receipt ${res.value!.receiptNumber} issued!'
                                : res.failure!.message,
                            isError: res.isError,
                          );
                        },
                      ),
                    ],
                    if (receipt != null) ...[
                      const SizedBox(height: 8),
                      FixMateButton(
                        label: 'View Receipt (${receipt.receiptNumber})',
                        variant: FixMateButtonVariant.secondary,
                        expanded: true,
                        onPressed: () => showReceiptViewerSheet(
                          context,
                          receipt: receipt,
                          acceptedProposal: proposals
                              .where((p) => p.status == ProposalStatus.accepted)
                              .firstOrNull,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FixMateButton(
                      label: 'Report Customer No-Show',
                      variant: FixMateButtonVariant.secondary,
                      size: FixMateButtonSize.sm,
                      icon: Icons.person_off_outlined,
                      onPressed: () async {
                        final dlg = await showFixMateConfirmDialog(
                          context: context,
                          title: 'Report No-Show',
                          message: 'Submitted for Admin review. Warnings are issued only after confirmed findings.',
                          confirmLabel: 'Submit Report',
                          destructive: true,
                          requireReason: true,
                        );
                        if (dlg?.confirmed == true && context.mounted) {
                          final res = store.submitNoShowReport(
                            bookingId: booking.id,
                            reporterId: user.id,
                            reason: dlg!.reason,
                          );
                          showFixMateSnack(
                            context,
                            res.isOk
                                ? 'No-show report submitted.'
                                : res.failure!.message,
                            isError: res.isError,
                          );
                        }
                      },
                    ),
                    if (booking.acceptedPricePkr != null)
                      FixMateStatusBadge(
                        label:
                            'Approved: ${formatPkr(booking.acceptedPricePkr!)}',
                        tone: FixMateBadgeTone.emerald,
                      )
                    else
                      Text(
                        'Customer has not yet approved a final price.',
                        style: context.textTheme.labelSmall?.copyWith(
                          color: colors.warning,
                        ),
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
}
