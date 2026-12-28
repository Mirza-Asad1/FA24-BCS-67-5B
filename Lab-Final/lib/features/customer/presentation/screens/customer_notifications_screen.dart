import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/formatters.dart';

/// Shared In-App Notifications screen supporting deep links directly to
/// booking details and price approval screens for both Customer & Provider.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final user = platform.activeUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Sign in required')));
    }

    final items = platform.notifications
        .where((n) => n.userId == user.id)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final colors = context.fmColors;

    return Scaffold(
      appBar: FixMateAppBar(
        glass: true,
        title: const Text('Notifications'),
        actions: [
          if (items.any((n) => !n.isRead))
            TextButton(
              onPressed: () => store.markAllNotificationsRead(user.id),
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: FixMateAmbientBackdrop(
        child: FixMateResponsiveContainer(
          maxWidth: 680,
          child: items.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(FixMateSpacing.lg),
                  child: FixMateEmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'All Caught Up',
                    message:
                        'Booking updates, price proposals, receipts, and Admin review findings appear here.',
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(FixMateSpacing.lg),
                  itemCount: items.length,
                  itemBuilder: (ctx, i) {
                    final n = items[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: FixMateSpacing.sm),
                      child: FixMateCard(
                        color: n.isRead
                            ? colors.surface
                            : colors.primarySoft.withValues(alpha: 0.45),
                        borderColor: n.isRead
                            ? colors.border
                            : colors.primary.withValues(alpha: 0.3),
                        onTap: () {
                          store.markNotificationRead(n.id);
                          final id = n.relatedEntityId;
                          if (id == null || !id.startsWith('bk-')) return;
                          if (user.role == UserRole.customer) {
                            if (n.type == NotificationType.priceProposed) {
                              context.push('/customer/price-approval/$id');
                            } else {
                              context.push('/customer/booking/$id');
                            }
                          } else if (user.role == UserRole.provider) {
                            context.push('/provider/booking/$id');
                          }
                        },
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: n.isRead
                                    ? colors.surfaceSubtle
                                    : colors.surface,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _iconFor(n.type),
                                size: 20,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(width: FixMateSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          n.title,
                                          style: context.textTheme.titleSmall
                                              ?.copyWith(
                                            fontWeight: n.isRead
                                                ? FontWeight.w600
                                                : FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (!n.isRead)
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: colors.primary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    n.body,
                                    style: context.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatDateTime(n.createdAt),
                                    style: context.textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  IconData _iconFor(NotificationType type) => switch (type) {
        NotificationType.priceProposed ||
        NotificationType.priceDecision =>
          Icons.receipt_long_outlined,
        NotificationType.urgentRequest => Icons.priority_high_rounded,
        NotificationType.warningIssued => Icons.warning_amber_rounded,
        NotificationType.paymentReceipt => Icons.payments_outlined,
        NotificationType.arrivalCheckIn => Icons.location_on_outlined,
        _ => Icons.notifications_active_outlined,
      };
}
