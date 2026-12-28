import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/entities/entities.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../domain/services/business_rules.dart';
import '../../../../shared/contact_launcher.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/reschedule_proposal_card.dart';
import '../../../../shared/ui_helpers.dart';

/// Booking Details & Tracking screen matching reference screen 6 (PDF Page 2).
/// Supports: 24h expiry countdown, Call/WhatsApp (unlocked post-request),
/// lifecycle timeline, dual check-in confirmation/dispute, mutual rescheduling,
/// configurable cancellation, price proposal link, receipts/PDF, disputes,
/// no-show reports, reviews, and Rebook draft creation.
class BookingDetailScreen extends ConsumerWidget {
  const BookingDetailScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final activeUser = platform.activeUser;
    final booking = platform.bookings
        .where((b) => b.id == bookingId)
        .firstOrNull;

    if (booking == null ||
        activeUser == null ||
        activeUser.role != UserRole.customer ||
        !BookingRules.canViewBooking(
          viewerId: activeUser.id,
          viewerRole: activeUser.role,
          booking: booking,
        )) {
      return Scaffold(
        appBar: const FixMateAppBar(title: Text('Booking Details')),
        body: const Center(
          child: FixMateErrorState(
            title: 'Booking Not Found',
            message: 'This booking is unavailable or not accessible to this account.',
          ),
        ),
      );
    }

    final colors = context.fmColors;
    final category = FixMateCategories.byId(booking.categoryId);
    final providerUser = platform.users
        .where((u) => u.id == booking.providerId)
        .firstOrNull;
    final events =
        platform.bookingEvents.where((e) => e.bookingId == booking.id).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final proposals =
        platform.priceProposals.where((p) => p.bookingId == booking.id).toList()
          ..sort((a, b) => b.proposedAt.compareTo(a.proposedAt));
    final pendingProposal = proposals
        .where((p) => p.status == ProposalStatus.pending)
        .firstOrNull;
    final acceptedProposal = proposals
        .where((p) => p.status == ProposalStatus.accepted)
        .firstOrNull;
    final receipt = platform.receipts
        .where((r) => r.bookingId == booking.id)
        .firstOrNull;
    final existingReview = platform.reviews
        .where((r) => r.bookingId == booking.id)
        .firstOrNull;
    final now = DateTime.now();
    final canReview = BookingRules.canSubmitReview(
      booking: booking,
      actorId: activeUser.id,
      existingReviews: platform.reviews,
    );
    final cancelEval = BookingRules.evaluateCancellation(
      booking: booking,
      now: now,
      policy: platform.policy,
    );

    return Scaffold(
      appBar: FixMateAppBar(
        glass: true,
        title: Text('Booking #${booking.bookingCode}'),
        subtitle: Text('${category.label} • ${booking.providerName}'),
      ),
      body: FixMateAmbientBackdrop(
        child: FixMateResponsiveContainer(
          maxWidth: 680,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              FixMateSpacing.lg,
              FixMateSpacing.md,
              FixMateSpacing.lg,
              FixMateSpacing.xxxl,
            ),
            children: [
              // Summary Header Card
              FixMateCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            booking.description,
                            style: context.textTheme.headlineSmall,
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (booking.urgent)
                          const FixMateStatusBadge(
                            label: 'Urgent Priority Flag',
                            tone: FixMateBadgeTone.warning,
                            icon: Icons.priority_high_rounded,
                            compact: true,
                          ),
                        if (booking.status ==
                            BookingStatus.pendingProviderResponse)
                          FixMateStatusBadge(
                            label: formatCountdown(
                              booking.expiresAt.difference(now),
                            ),
                            tone: FixMateBadgeTone.warning,
                            icon: Icons.hourglass_bottom_rounded,
                            compact: true,
                          ),
                        if (booking.acceptedPricePkr != null)
                          FixMateStatusBadge(
                            label:
                                'Approved: ${formatPkr(booking.acceptedPricePkr!)}',
                            tone: FixMateBadgeTone.emerald,
                            compact: true,
                          ),
                      ],
                    ),
                    const Divider(height: 24),
                    _InfoRow(
                      icon: Icons.build_outlined,
                      text: '${category.label} with ${booking.providerName}',
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.calendar_today_outlined,
                      text:
                          '${formatDateTime(booking.preferredStart)} (${booking.durationEstimateMinutes} mins)',
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.location_on_outlined,
                      text: booking.addressSnapshot,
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
                        'Visit instructions: ${booking.specialInstructions}',
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),

              if (!const {
                BookingStatus.rejected,
                BookingStatus.expired,
                BookingStatus.cancelled,
              }.contains(booking.status)) ...[
                const SizedBox(height: FixMateSpacing.md),
                _ProgressTracker(booking: booking),
              ],

              // Pending Price Proposal CTA
              if (pendingProposal != null) ...[
                const SizedBox(height: FixMateSpacing.md),
                FixMateHeroCard(
                  padding: const EdgeInsets.all(FixMateSpacing.lg),
                  onTap: () =>
                      context.push('/customer/price-approval/${booking.id}'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Final Price Proposal Ready',
                              style: context.textTheme.titleSmall?.copyWith(
                                color: FixMatePalette.accent,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formatPkr(pendingProposal.totalPkr),
                              style: context.textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'Requires your explicit approval or decline.',
                              style: context.textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: FixMatePalette.accent,
                      ),
                    ],
                  ),
                ),
              ],

              // Dual Check-In confirmation prompt (Brief §7)
              if (booking.checkInStatus ==
                      CheckInStatus.providerReportedArrived &&
                  booking.customerId == activeUser.id) ...[
                const SizedBox(height: FixMateSpacing.md),
                FixMateCard(
                  borderColor: colors.accent,
                  color: colors.accentSoft.withValues(alpha: 0.45),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Provider Marked Arrived',
                        style: context.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${booking.providerName} recorded arrival at ${booking.providerArrivedAt != null ? formatTime(booking.providerArrivedAt!) : 'now'}. Confirm arrival or report a disagreement.',
                        style: context.textTheme.bodySmall,
                      ),
                      const SizedBox(height: FixMateSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: FixMateButton(
                              label: 'Confirm Arrived',
                              size: FixMateButtonSize.sm,
                              onPressed: () {
                                store.respondArrivalCheckIn(
                                  bookingId: booking.id,
                                  customerId: activeUser.id,
                                  confirm: true,
                                );
                                showFixMateSnack(context, 'Arrival confirmed.');
                              },
                            ),
                          ),
                          const SizedBox(width: FixMateSpacing.sm),
                          Expanded(
                            child: FixMateButton(
                              label: 'Disagree',
                              variant: FixMateButtonVariant.secondary,
                              size: FixMateButtonSize.sm,
                              onPressed: () async {
                                final res = await showFixMateConfirmDialog(
                                  context: context,
                                  title: 'Arrival Disagreement',
                                  message: 'Your disagreement is logged alongside the arrival timestamp for review.',
                                  confirmLabel: 'Report',
                                  destructive: true,
                                  requireReason: true,
                                );
                                if (res?.confirmed == true && context.mounted) {
                                  store.respondArrivalCheckIn(
                                    bookingId: booking.id,
                                    customerId: activeUser.id,
                                    confirm: false,
                                    reason: res!.reason,
                                  );
                                  showFixMateSnack(
                                    context,
                                    'Arrival disagreement logged.',
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],

              // Pending Mutual Reschedule Request
              if (RescheduleProposalCard.isPending(booking)) ...[
                const SizedBox(height: FixMateSpacing.md),
                RescheduleProposalCard(
                  booking: booking,
                  viewerId: activeUser.id,
                ),
              ],

              // Direct Communication (Unlocked AFTER booking request submission; NO in-app chat)
              if (providerUser != null && providerUser.phone.isNotEmpty) ...[
                const SizedBox(height: FixMateSpacing.md),
                FixMateCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Direct Provider Contact (${providerUser.phone})',
                        style: context.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'No in-app chat in initial release. Calls or WhatsApp never confirm a booking by themselves.',
                        style: context.textTheme.labelSmall,
                      ),
                      const SizedBox(height: FixMateSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: FixMateButton(
                              label: 'Call',
                              icon: Icons.call_rounded,
                              variant: FixMateButtonVariant.secondary,
                              size: FixMateButtonSize.sm,
                              onPressed: () async {
                                final ok =
                                    await ContactLauncherService.launchPhoneCall(
                                      providerUser.phone,
                                    );
                                if (!ok && context.mounted) {
                                  showFixMateSnack(
                                    context,
                                    'Dialer unavailable. Phone: ${providerUser.phone}',
                                  );
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: FixMateSpacing.sm),
                          Expanded(
                            child: FixMateButton(
                              label: 'WhatsApp',
                              icon: Icons.chat_outlined,
                              variant: FixMateButtonVariant.whatsapp,
                              size: FixMateButtonSize.sm,
                              onPressed: () =>
                                  ContactLauncherService.launchWhatsApp(
                                    phone: providerUser.phone,
                                    prefilledText:
                                        'Hi ${booking.providerName}, regarding FixMate booking #${booking.bookingCode}.',
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],

              // Status Timeline
              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Booking Timeline',
                      style: context.textTheme.titleMedium,
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    if (events.isEmpty)
                      Text(
                        'Request created.',
                        style: context.textTheme.bodySmall,
                      )
                    else
                      ...events.map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                margin: const EdgeInsets.only(top: 4),
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: colors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      e.summary,
                                      style: context.textTheme.titleSmall,
                                    ),
                                    if (e.reason != null &&
                                        e.reason!.isNotEmpty)
                                      Text(
                                        'Reason: ${e.reason}',
                                        style: context.textTheme.bodySmall,
                                      ),
                                    Text(
                                      '${e.actorName} • ${formatDateTime(e.createdAt)}',
                                      style: context.textTheme.labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Payments & Receipt + Honest Gateway Status
              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Payment & Receipts',
                      style: context.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    if (receipt != null) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${receipt.receiptNumber} • ${formatPkr(receipt.amountPkr)} (${receipt.statusLabel})',
                              style: context.textTheme.bodyMedium,
                            ),
                          ),
                          FixMateButton(
                            label: 'View Receipt',
                            size: FixMateButtonSize.sm,
                            onPressed: () => showReceiptViewerSheet(
                              context,
                              receipt: receipt,
                              acceptedProposal: acceptedProposal,
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      const FixMateDisclaimerBanner(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'Cash Receipt / Unconfigured Digital Gateway',
                        message: 'Pay cash after approved completion (provider records your receipt). Digital online checkout remains disabled until gateway credentials & webhook verification are active.',
                        tone: FixMateBannerTone.info,
                      ),
                      if (booking.acceptedPricePkr != null) ...[
                        const SizedBox(height: FixMateSpacing.sm),
                        FixMateButton(
                          label: 'Try Digital Payment (Server Check)',
                          variant: FixMateButtonVariant.secondary,
                          size: FixMateButtonSize.sm,
                          onPressed: () async {
                            final res = await store.attemptDigitalPayment(
                              bookingId: booking.id,
                              customerId: activeUser.id,
                            );
                            if (context.mounted) {
                              showFixMateSnack(
                                context,
                                res.isError ? res.failure!.message : res.value!,
                                isError: res.isError,
                              );
                            }
                          },
                        ),
                      ],
                    ],
                  ],
                ),
              ),

              // Actions Matrix: Reschedule, Cancel, Review, Dispute, No-show, Rebook
              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (proposals.isNotEmpty)
                      FixMateButton(
                        label: 'Price History',
                        variant: FixMateButtonVariant.secondary,
                        size: FixMateButtonSize.sm,
                        icon: Icons.receipt_long_outlined,
                        onPressed: () => context.push(
                          '/customer/price-approval/${booking.id}',
                        ),
                      ),
                    if (booking.status == BookingStatus.confirmed ||
                        booking.status == BookingStatus.pendingProviderResponse)
                      FixMateButton(
                        label: 'Propose Reschedule',
                        variant: FixMateButtonVariant.secondary,
                        size: FixMateButtonSize.sm,
                        icon: Icons.edit_calendar_outlined,
                        onPressed: () => _openRescheduleSheet(
                          context,
                          ref,
                          booking,
                          activeUser.id,
                        ),
                      ),
                    if (cancelEval.allowed)
                      FixMateButton(
                        label: 'Cancel Booking',
                        variant: FixMateButtonVariant.destructive,
                        size: FixMateButtonSize.sm,
                        onPressed: () async {
                          final res = await showFixMateConfirmDialog(
                            context: context,
                            title: 'Cancel #${booking.bookingCode}?',
                            message: cancelEval.message,
                            confirmLabel: 'Confirm Cancel',
                            destructive: true,
                            requireReason: true,
                          );
                          if (res?.confirmed == true && context.mounted) {
                            final out = store.cancelBooking(
                              bookingId: booking.id,
                              actorId: activeUser.id,
                              reason: res!.reason,
                            );
                            showFixMateSnack(
                              context,
                              out.isOk
                                  ? 'Booking cancelled.'
                                  : out.failure!.message,
                              isError: out.isError,
                            );
                          }
                        },
                      ),
                    if (canReview)
                      FixMateButton(
                        label: 'Write Review',
                        variant: FixMateButtonVariant.accent,
                        size: FixMateButtonSize.sm,
                        icon: Icons.star_outline_rounded,
                        onPressed: () => _openReviewSheet(
                          context,
                          ref,
                          booking,
                          activeUser.id,
                        ),
                      ),
                    if (existingReview != null)
                      FixMateStatusBadge(
                        label: 'Reviewed (${existingReview.rating}★)',
                        tone: FixMateBadgeTone.gold,
                      ),
                    FixMateButton(
                      label: 'Report Dispute',
                      variant: FixMateButtonVariant.secondary,
                      size: FixMateButtonSize.sm,
                      icon: Icons.flag_outlined,
                      onPressed: () => _openDisputeSheet(
                        context,
                        ref,
                        booking,
                        activeUser.id,
                      ),
                    ),
                    FixMateButton(
                      label: 'Report No-Show',
                      variant: FixMateButtonVariant.secondary,
                      size: FixMateButtonSize.sm,
                      icon: Icons.person_off_outlined,
                      onPressed: () async {
                        final res = await showFixMateConfirmDialog(
                          context: context,
                          title: 'Report No-Show',
                          message: 'A report is NOT proof. Admin reviews every report before issuing any confirmed warning.',
                          confirmLabel: 'Submit Report',
                          destructive: true,
                          requireReason: true,
                        );
                        if (res?.confirmed == true && context.mounted) {
                          final out = store.submitNoShowReport(
                            bookingId: booking.id,
                            reporterId: activeUser.id,
                            reason: res!.reason,
                          );
                          showFixMateSnack(
                            context,
                            out.isOk
                                ? 'No-show report submitted for Admin review.'
                                : out.failure!.message,
                            isError: out.isError,
                          );
                        }
                      },
                    ),
                    if (booking.status.isTerminal)
                      FixMateButton(
                        label: 'Rebook as New Request',
                        icon: Icons.replay_rounded,
                        size: FixMateButtonSize.sm,
                        onPressed: () => context.push(
                          '/customer/book/${booking.providerId}?desc=${Uri.encodeComponent(booking.description)}',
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

  void _openRescheduleSheet(
    BuildContext context,
    WidgetRef ref,
    Booking booking,
    String actorId,
  ) {
    DateTime pickedDate = booking.preferredStart.add(const Duration(days: 1));
    TimeOfDay pickedTime = TimeOfDay.fromDateTime(booking.preferredStart);
    final reasonCtrl = TextEditingController();

    showFixMateGlassSheet<void>(
      context: context,
      title: 'Mutual Reschedule',
      subtitle: 'Both parties must confirm before schedule changes.',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: FixMateButton(
                    label: formatDateShort(pickedDate),
                    variant: FixMateButtonVariant.secondary,
                    size: FixMateButtonSize.sm,
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: pickedDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                      );
                      if (d != null) setSheet(() => pickedDate = d);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FixMateButton(
                    label: pickedTime.format(ctx),
                    variant: FixMateButtonVariant.secondary,
                    size: FixMateButtonSize.sm,
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime: pickedTime,
                      );
                      if (t != null) setSheet(() => pickedTime = t);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: FixMateSpacing.md),
            FixMateTextField(
              label: 'Reason for Reschedule',
              controller: reasonCtrl,
              maxLines: 2,
              hintText: 'e.g. Family commitment in the morning',
            ),
            const SizedBox(height: FixMateSpacing.lg),
            FixMateButton(
              label: 'Send Reschedule Proposal',
              expanded: true,
              onPressed: () {
                final proposed = DateTime(
                  pickedDate.year,
                  pickedDate.month,
                  pickedDate.day,
                  pickedTime.hour,
                  pickedTime.minute,
                );
                final res = ref
                    .read(fixMateStoreProvider.notifier)
                    .proposeReschedule(
                      bookingId: booking.id,
                      actorId: actorId,
                      proposedStart: proposed,
                      reason: reasonCtrl.text.trim().isEmpty
                          ? 'Requested schedule update'
                          : reasonCtrl.text.trim(),
                    );
                Navigator.of(ctx).pop();
                showFixMateSnack(
                  context,
                  res.isOk
                      ? 'Reschedule proposal sent for confirmation.'
                      : res.failure!.message,
                  isError: res.isError,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openReviewSheet(
    BuildContext context,
    WidgetRef ref,
    Booking booking,
    String customerId,
  ) {
    int stars = 5;
    final commentCtrl = TextEditingController();
    showFixMateGlassSheet<void>(
      context: context,
      title: 'Rate ${booking.providerName}',
      subtitle: 'One review per completed booking (#${booking.bookingCode})',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                5,
                (i) => IconButton(
                  iconSize: 36,
                  onPressed: () => setSheet(() => stars = i + 1),
                  icon: Icon(
                    i < stars ? Icons.star_rounded : Icons.star_border_rounded,
                    color: FixMatePalette.accent,
                  ),
                ),
              ),
            ),
            const SizedBox(height: FixMateSpacing.sm),
            FixMateTextField(
              label: 'Your Feedback',
              hintText: 'Share punctuality, pricing clarity, and work quality',
              controller: commentCtrl,
              maxLines: 3,
            ),
            const SizedBox(height: FixMateSpacing.lg),
            FixMateButton(
              label: 'Submit Review',
              expanded: true,
              onPressed: () {
                final res = ref
                    .read(fixMateStoreProvider.notifier)
                    .submitReview(
                      bookingId: booking.id,
                      customerId: customerId,
                      rating: stars,
                      comment: commentCtrl.text.trim().isEmpty
                          ? 'Completed service smoothly.'
                          : commentCtrl.text.trim(),
                    );
                Navigator.of(ctx).pop();
                showFixMateSnack(
                  context,
                  res.isOk
                      ? 'Thank you! Provider rating updated.'
                      : res.failure!.message,
                  isError: res.isError,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openDisputeSheet(
    BuildContext context,
    WidgetRef ref,
    Booking booking,
    String reporterId,
  ) {
    DisputeCategory cat = DisputeCategory.overcharge;
    final descCtrl = TextEditingController();
    final attachCtrl = TextEditingController();

    showFixMateGlassSheet<void>(
      context: context,
      title: 'Complaint / Payment Dispute',
      subtitle: 'Admin reviews every ticket manually (#${booking.bookingCode})',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: DisputeCategory.values
                  .map(
                    (c) => FixMateFilterChip(
                      label: c.label,
                      selected: cat == c,
                      onTap: () => setSheet(() => cat = c),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: FixMateSpacing.md),
            FixMateTextField(
              label: 'Describe the Issue',
              controller: descCtrl,
              maxLines: 3,
            ),
            const SizedBox(height: FixMateSpacing.md),
            FixMateTextField(
              label: 'Screenshot Reference (Optional)',
              hintText: 'e.g. receipt-screenshot.png',
              controller: attachCtrl,
            ),
            const SizedBox(height: FixMateSpacing.lg),
            FixMateButton(
              label: 'Submit Dispute Ticket',
              variant: FixMateButtonVariant.destructive,
              expanded: true,
              onPressed: () {
                final res = ref
                    .read(fixMateStoreProvider.notifier)
                    .submitDispute(
                      bookingId: booking.id,
                      reporterId: reporterId,
                      category: cat,
                      description: descCtrl.text,
                      attachmentNote: attachCtrl.text,
                    );
                Navigator.of(ctx).pop();
                showFixMateSnack(
                  context,
                  res.isOk
                      ? 'Dispute submitted for Admin review.'
                      : res.failure!.message,
                  isError: res.isError,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: context.fmColors.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: context.textTheme.bodyMedium)),
      ],
    );
  }
}

/// The five steps of a booking, from the times saved on the booking itself.
class _ProgressTracker extends StatelessWidget {
  const _ProgressTracker({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final current = switch (b.status) {
      BookingStatus.pendingProviderResponse => 0,
      BookingStatus.confirmed => 1,
      BookingStatus.providerArrived => 2,
      BookingStatus.inProgress => 3,
      _ => 4,
    };
    String at(DateTime? time, String waiting) =>
        time == null ? waiting : formatDateTime(time);
    final arrivedAt = b.customerConfirmedArrivalAt ?? b.providerArrivedAt;

    final steps = [
      ('Request sent', formatDateTime(b.createdAt)),
      (
        'Confirmed',
        current >= 1 ? '${b.providerName} accepted' : 'Waiting for the provider',
      ),
      ('Provider arrived', at(arrivedAt, 'Not arrived yet')),
      ('Work in progress', at(b.startedAt, 'Not started yet')),
      ('Completed', at(b.completedAt, 'Pay after the work is done')),
    ];

    return FixMateCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            _ProgressStep(
              title: steps[i].$1,
              detail: steps[i].$2,
              done: i <= current,
              isCurrent: i == current,
              isLast: i == steps.length - 1,
            ),
        ],
      ),
    );
  }
}

class _ProgressStep extends StatelessWidget {
  const _ProgressStep({
    required this.title,
    required this.detail,
    required this.done,
    required this.isCurrent,
    required this.isLast,
  });

  final String title;
  final String detail;
  final bool done;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    return Semantics(
      label: '$title, ${isCurrent ? 'current step' : done ? 'done' : 'not yet'}',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCurrent
                        ? colors.primary
                        : Colors.white.withValues(alpha: done ? 0.2 : 0.04),
                    border: Border.all(
                      color: isCurrent
                          ? colors.primary
                          : Colors.white.withValues(alpha: 0.4),
                    ),
                  ),
                  child: done
                      ? Icon(
                          Icons.check_rounded,
                          size: 17,
                          color: isCurrent
                              ? FixMatePalette.onPrimary
                              : colors.textPrimary,
                        )
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.2,
                      color: Colors.white.withValues(
                        alpha: done && !isCurrent ? 0.45 : 0.18,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 3, bottom: isLast ? 0 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.textTheme.titleMedium?.copyWith(
                        color: done ? colors.textPrimary : colors.textMuted,
                      ),
                    ),
                    Text(detail, style: context.textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
