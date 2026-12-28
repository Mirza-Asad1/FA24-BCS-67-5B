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
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';

/// Provider Dashboard matching reference Provider screen 1 (PDF Page 2).
class ProviderDashboardScreen extends ConsumerWidget {
  const ProviderDashboardScreen({super.key, required this.onJumpTab});

  final ValueChanged<int> onJumpTab;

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

    final myBookings =
        platform.bookings.where((b) => b.providerId == user.id).toList()
          ..sort((a, b) => a.preferredStart.compareTo(b.preferredStart));

    final now = DateTime.now();
    final todayBookings = myBookings
        .where(
          (b) =>
              b.status.occupiesSchedule &&
              b.preferredStart.year == now.year &&
              b.preferredStart.month == now.month &&
              b.preferredStart.day == now.day,
        )
        .length;
    final pendingRequests = myBookings
        .where((b) => b.status == BookingStatus.pendingProviderResponse)
        .length;
    final upcoming = myBookings
        .where((b) => !b.status.isTerminal)
        .take(3)
        .toList();

    final monthEarnings = platform.payments
        .where(
          (p) =>
              p.payeeId == user.id &&
              p.createdAt.year == now.year &&
              p.createdAt.month == now.month &&
              (p.status == PaymentStatus.recordedCash ||
                  p.status == PaymentStatus.verifiedDigital),
        )
        .fold<int>(0, (sum, p) => sum + p.amountPkr);

    final unreadCount = platform.notifications
        .where((n) => n.userId == user.id && !n.isRead)
        .length;
    final colors = context.fmColors;
    final newRequest = (platform.bookings
            .where(
              (b) =>
                  b.providerId == user.id &&
                  b.status == BookingStatus.pendingProviderResponse,
            )
            .toList()
          ..sort((a, b) => a.expiresAt.compareTo(b.expiresAt)))
        .firstOrNull;

    return FixMateAmbientBackdrop(
      child: SafeArea(
        bottom: false,
        child: FixMateResponsiveContainer(
          maxWidth: 680,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              FixMateSpacing.lg,
              FixMateSpacing.md,
              FixMateSpacing.lg,
              116,
            ),
            children: [
              Row(
                children: [
                  FixMateAvatar(initials: profile.initials, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Good day', style: context.textTheme.bodySmall),
                        Text(
                          profile.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () =>
                        store.toggleProviderOnline(user.id, !profile.isOnline),
                    child: FixMateStatusBadge(
                      label: profile.isOnline ? 'Online' : 'Offline',
                      tone: profile.isOnline
                          ? FixMateBadgeTone.emerald
                          : FixMateBadgeTone.neutral,
                      showDot: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FixMateCircleIconButton(
                    icon: Icons.notifications_none_rounded,
                    badgeCount: unreadCount,
                    tooltip: 'Notifications',
                    onPressed: () => context.push('/provider/notifications'),
                  ),
                ],
              ),
              if (user.accountStatus == AccountStatus.suspended) ...[
                const SizedBox(height: FixMateSpacing.md),
                const FixMateDisclaimerBanner(
                  icon: Icons.block_rounded,
                  title: 'Account Suspended',
                  message: 'Your account is currently suspended by Admin and cannot receive new booking requests.',
                  tone: FixMateBannerTone.error,
                ),
              ],
              const SizedBox(height: FixMateSpacing.lg),

              FixMateHeroCard(
                padding: const EdgeInsets.all(FixMateSpacing.xl),
                onTap: () => onJumpTab(3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'This Month Earnings',
                            style: context.textTheme.labelMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.78),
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
                    const SizedBox(height: 6),
                    Text(
                      formatPkr(monthEarnings),
                      style: context.textTheme.displaySmall?.copyWith(
                        fontSize: 40,
                        letterSpacing: -1.1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: FixMatePalette.accent,
                        ),
                        Text(
                          '${profile.ratingAggregate.toStringAsFixed(1)} rating',
                          style: context.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                        Text(
                          '• ${profile.completedJobsCount} completed jobs',
                          style: context.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),

              FixMateCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: FixMateSpacing.md,
                  vertical: 4,
                ),
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    profile.isOnline
                        ? 'Available for New Requests'
                        : 'Temporarily Offline',
                    style: context.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    profile.isOnline
                        ? 'Visible in ${profile.serviceAreas.take(2).join(", ")}'
                        : 'Hidden from Online-Only filters',
                    style: context.textTheme.labelSmall,
                  ),
                  value: profile.isOnline,
                  onChanged: (v) => store.toggleProviderOnline(user.id, v),
                ),
              ),
              if (newRequest != null) ...[
                const SizedBox(height: FixMateSpacing.xl),
                Text('New Request', style: context.textTheme.headlineSmall),
                const SizedBox(height: FixMateSpacing.md),
                _NewRequestCard(
                  booking: newRequest,
                  onAccept: () {
                    final res = store.acceptBooking(
                      bookingId: newRequest.id,
                      providerId: user.id,
                    );
                    showFixMateSnack(
                      context,
                      res.isOk
                          ? 'Booking #${newRequest.bookingCode} confirmed!'
                          : res.failure!.message,
                      isError: res.isError,
                    );
                  },
                ),
              ],
              const SizedBox(height: FixMateSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: FixMateCard(
                      onTap: () => onJumpTab(2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Today's Bookings",
                            style: context.textTheme.labelSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$todayBookings',
                            style: context.textTheme.headlineMedium?.copyWith(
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
                      onTap: () => onJumpTab(1),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pending Requests',
                            style: context.textTheme.labelSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$pendingRequests',
                            style: context.textTheme.headlineMedium?.copyWith(
                              color: colors.accentDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FixMateSpacing.xl),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Upcoming Bookings',
                      style: context.textTheme.titleLarge?.copyWith(
                        color: colors.secondary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => onJumpTab(1),
                    child: const Text('View All'),
                  ),
                ],
              ),
              const SizedBox(height: FixMateSpacing.xs),
              if (upcoming.isEmpty)
                const FixMateEmptyState(
                  icon: Icons.event_note_outlined,
                  title: 'No Upcoming Bookings',
                  message:
                      'New customer requests appear in your Requests inbox.',
                )
              else
                ...upcoming.map(
                  (b) => Padding(
                    padding: const EdgeInsets.only(bottom: FixMateSpacing.sm),
                    child: FixMateCard(
                      onTap: () => context.push('/provider/booking/${b.id}'),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: colors.primarySoft,
                              borderRadius: FixMateRadius.mdAll,
                            ),
                            child: Icon(
                              FixMateCategories.byId(b.categoryId).icon,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(width: FixMateSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${b.customerName} • #${b.bookingCode}',
                                  style: context.textTheme.titleSmall,
                                ),
                                Text(
                                  '${formatDateTime(b.preferredStart)} • ${b.areaLabel}',
                                  style: context.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 148),
                            child: FixMateStatusBadge(
                              label: b.status.label,
                              tone: bookingStatusTone(b.status),
                              compact: true,
                            ),
                          ),
                        ],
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

/// The request that runs out first, with a direct accept button.
class _NewRequestCard extends StatelessWidget {
  const _NewRequestCard({required this.booking, required this.onAccept});

  final Booking booking;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    return FixMateCard(
      gradient: FixMatePalette.aiGradient,
      padding: const EdgeInsets.all(18),
      onTap: () => context.push('/provider/booking/${b.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (b.urgent)
                const FixMateStatusBadge(
                  label: 'Urgent Priority',
                  tone: FixMateBadgeTone.warning,
                  compact: true,
                ),
              FixMateStatusBadge(
                label: formatCountdown(b.expiresAt.difference(DateTime.now())),
                tone: FixMateBadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: FixMateSpacing.md),
          Text(
            b.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.headlineSmall,
          ),
          const SizedBox(height: FixMateSpacing.sm),
          Text(
            '${b.customerName}, ${b.areaLabel}\n${formatDateTime(b.preferredStart)}',
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.fmColors.textSecondary,
            ),
          ),
          const SizedBox(height: FixMateSpacing.lg),
          FixMateButton(
            label: 'Accept Booking',
            size: FixMateButtonSize.lg,
            icon: Icons.check_rounded,
            expanded: true,
            onPressed: onAccept,
          ),
        ],
      ),
    );
  }
}
