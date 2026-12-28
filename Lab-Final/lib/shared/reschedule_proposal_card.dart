import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/fixmate_theme.dart';
import '../core/theme/fixmate_tokens.dart';
import '../core/widgets/widgets.dart';
import '../data/repositories/fixmate_store.dart';
import '../domain/entities/entities.dart';
import '../domain/enums/domain_enums.dart';
import 'formatters.dart';
import 'ui_helpers.dart';

/// A pending reschedule request, for both the customer and the provider. Only
/// the party that did not propose the new time can answer it.
class RescheduleProposalCard extends ConsumerWidget {
  const RescheduleProposalCard({
    super.key,
    required this.booking,
    required this.viewerId,
  });

  final Booking booking;
  final String viewerId;

  static bool isPending(Booking booking) =>
      booking.rescheduleRequest?.status == RescheduleStatus.pending;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = booking.rescheduleRequest!;
    final store = ref.read(fixMateStoreProvider.notifier);
    return FixMateCard(
      borderColor: context.fmColors.info,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Reschedule Proposal', style: context.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            'Proposed new slot: ${formatDateTime(request.proposedStart)}',
            style: context.textTheme.bodyMedium,
          ),
          Text(
            'Reason: ${request.reason}',
            style: context.textTheme.bodySmall,
          ),
          if (request.proposedById != viewerId) ...[
            const SizedBox(height: FixMateSpacing.md),
            Row(
              children: [
                Expanded(
                  child: FixMateButton(
                    label: 'Accept New Time',
                    size: FixMateButtonSize.sm,
                    onPressed: () {
                      final r = store.respondToReschedule(
                        bookingId: booking.id,
                        actorId: viewerId,
                        accept: true,
                      );
                      showFixMateSnack(
                        context,
                        r.isOk
                            ? 'Schedule updated by mutual agreement.'
                            : r.failure!.message,
                        isError: r.isError,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FixMateButton(
                    label: 'Decline',
                    variant: FixMateButtonVariant.secondary,
                    size: FixMateButtonSize.sm,
                    onPressed: () {
                      store.respondToReschedule(
                        bookingId: booking.id,
                        actorId: viewerId,
                        accept: false,
                      );
                      showFixMateSnack(context, 'Original schedule preserved.');
                    },
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 6),
            Text(
              'Waiting for ${viewerId == booking.customerId ? booking.providerName : booking.customerName} to confirm.',
              style: context.textTheme.labelSmall,
            ),
          ],
        ],
      ),
    );
  }
}
