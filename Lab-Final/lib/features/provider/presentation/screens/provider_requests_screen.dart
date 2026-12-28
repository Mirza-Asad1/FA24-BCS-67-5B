import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';

/// Booking Request Inbox matching reference Provider screen 2 (PDF Page 2).
class ProviderRequestsScreen extends ConsumerStatefulWidget {
  const ProviderRequestsScreen({super.key, this.initialFilter = 0});

  final int initialFilter;

  @override
  ConsumerState<ProviderRequestsScreen> createState() =>
      _ProviderRequestsScreenState();
}

class _ProviderRequestsScreenState
    extends ConsumerState<ProviderRequestsScreen> {
  late int _filter;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final user = platform.activeUser;
    if (user == null) return const SizedBox.shrink();

    final mine = platform.bookings
        .where((b) => b.providerId == user.id)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final newList = mine
        .where((b) => b.status == BookingStatus.pendingProviderResponse)
        .toList();
    final acceptedList =
        mine.where((b) => b.status.occupiesSchedule).toList();
    final completedList = mine.where((b) => b.status.isTerminal).toList();

    final shown = switch (_filter) {
      0 => newList,
      1 => acceptedList,
      _ => completedList,
    };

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
                _filter == 1 ? 'Active Bookings' : 'Booking Requests',
                style: context.textTheme.headlineMedium?.copyWith(
                  color: context.fmColors.secondary,
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FixMateFilterChip(
                    label: 'New (${newList.length})',
                    selected: _filter == 0,
                    onTap: () => setState(() => _filter = 0),
                  ),
                  FixMateFilterChip(
                    label: 'Accepted (${acceptedList.length})',
                    selected: _filter == 1,
                    onTap: () => setState(() => _filter = 1),
                  ),
                  FixMateFilterChip(
                    label: 'Completed (${completedList.length})',
                    selected: _filter == 2,
                    onTap: () => setState(() => _filter = 2),
                  ),
                ],
              ),
              const SizedBox(height: FixMateSpacing.lg),
              if (shown.isEmpty)
                FixMateEmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'Nothing Here Yet',
                  message: _filter == 0
                      ? 'Pending requests expire automatically after 24 hours if unanswered.'
                      : 'Accepted and completed bookings appear in their respective tabs.',
                )
              else
                ...shown.map((b) {
                  final remaining = b.expiresAt.difference(DateTime.now());
                  return Padding(
                    padding: const EdgeInsets.only(bottom: FixMateSpacing.md),
                    child: FixMateCard(
                      onTap: () => context.push('/provider/booking/${b.id}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '#${b.bookingCode} • ${b.customerName}',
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
                            '${b.areaLabel} • ${formatDateTime(b.preferredStart)}',
                            style: context.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (b.urgent)
                                const FixMateStatusBadge(
                                  label: 'Urgent Priority',
                                  tone: FixMateBadgeTone.warning,
                                  compact: true,
                                ),
                              if (b.status ==
                                  BookingStatus.pendingProviderResponse)
                                FixMateStatusBadge(
                                  label: formatCountdown(remaining),
                                  tone: FixMateBadgeTone.warning,
                                  compact: true,
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            b.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.bodyMedium,
                          ),
                          if (b.status ==
                              BookingStatus.pendingProviderResponse) ...[
                            const SizedBox(height: FixMateSpacing.md),
                            Row(
                              children: [
                                Expanded(
                                  child: FixMateButton(
                                    label: 'Accept',
                                    size: FixMateButtonSize.sm,
                                    onPressed: () {
                                      final res = store.acceptBooking(
                                        bookingId: b.id,
                                        providerId: user.id,
                                      );
                                      showFixMateSnack(
                                        context,
                                        res.isOk
                                            ? 'Booking #${b.bookingCode} confirmed!'
                                            : res.failure!.message,
                                        isError: res.isError,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FixMateButton(
                                    label: 'Reject',
                                    variant: FixMateButtonVariant.secondary,
                                    size: FixMateButtonSize.sm,
                                    onPressed: () async {
                                      final dlg = await showFixMateConfirmDialog(
                                        context: context,
                                        title: 'Reject #${b.bookingCode}?',
                                        message:
                                            'Please provide a brief reason to inform the customer.',
                                        confirmLabel: 'Reject Request',
                                        destructive: true,
                                        requireReason: true,
                                      );
                                      if (dlg?.confirmed == true &&
                                          context.mounted) {
                                        final res = store.rejectBooking(
                                          bookingId: b.id,
                                          providerId: user.id,
                                          reason: dlg!.reason,
                                        );
                                        showFixMateSnack(
                                          context,
                                          res.isOk
                                              ? 'Request rejected.'
                                              : res.failure!.message,
                                          isError: res.isError,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
