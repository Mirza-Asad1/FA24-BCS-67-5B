import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/admin_sync.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';
import '../widgets/admin_charts.dart';

/// Overview Analytics Dashboard matching the approved Admin reference screen.
class AdminOverviewSection extends ConsumerWidget {
  const AdminOverviewSection({super.key, required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final customers =
        platform.users.where((u) => u.role == UserRole.customer).length;
    final providers =
        platform.users.where((u) => u.role == UserRole.provider).length;
    final totalBookings = platform.bookings.length;
    final totalPayments = platform.payments
        .fold<int>(0, (sum, p) => sum + p.amountPkr);
    final openDisputes = platform.disputes
        .where(
          (d) =>
              d.status == DisputeStatus.open ||
              d.status == DisputeStatus.underReview,
        )
        .length;
    final pendingNoShows = platform.noShowReports
        .where((r) => r.reviewStatus == NoShowReviewStatus.submitted)
        .length;

    final completedCount = platform.bookings
        .where((b) => b.status == BookingStatus.completed)
        .length;
    final inProgressCount = platform.bookings
        .where(
          (b) =>
              b.status == BookingStatus.inProgress ||
              b.status == BookingStatus.providerArrived,
        )
        .length;
    final pendingCount = platform.bookings
        .where((b) => b.status == BookingStatus.pendingProviderResponse)
        .length;
    final otherCount =
        totalBookings - completedCount - inProgressCount - pendingCount;

    final recent = [...platform.bookings]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return ListView(
      padding: const EdgeInsets.all(FixMateSpacing.xl),
      children: [
        FixMateDisclaimerBanner(
          icon: Icons.admin_panel_settings_outlined,
          title: ref.watch(firebaseModeProvider)
              ? 'Admin Oversight Scope (Newest ${AdminSync.listLimit} Records)'
              : 'Admin Oversight Scope (Local Demo Data)',
          message:
              'Admin manages users, categories, disputes, no-show findings, discounts, and policies. Routine booking approval and silent price edits are intentionally disabled.',
          tone: FixMateBannerTone.info,
        ),
        const SizedBox(height: FixMateSpacing.lg),

        // KPI grid
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 900
                ? 4
                : (constraints.maxWidth >= 520 ? 2 : 1);
            const spacing = FixMateSpacing.md;
            final cardWidth =
                (constraints.maxWidth - (spacing * (cols - 1))) / cols;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                _KpiCard(
                  width: cardWidth,
                  icon: Icons.people_outline_rounded,
                  label: 'Customers',
                  value: '$customers',
                  accent: FixMatePalette.primary,
                ),
                _KpiCard(
                  width: cardWidth,
                  icon: Icons.engineering_outlined,
                  label: 'Service Providers',
                  value: '$providers',
                  accent: FixMatePalette.info,
                ),
                _KpiCard(
                  width: cardWidth,
                  icon: Icons.calendar_month_outlined,
                  label: 'Total Bookings',
                  value: '$totalBookings',
                  accent: FixMatePalette.accentDark,
                ),
                _KpiCard(
                  width: cardWidth,
                  icon: Icons.payments_outlined,
                  label: 'Recorded Payments',
                  value: formatPkr(totalPayments),
                  accent: FixMatePalette.success,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: FixMateSpacing.lg),

        // Charts row
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 820;
            final activityCard = FixMateCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bookings Activity', style: context.textTheme.titleMedium),
                  Text(
                    'Current live store snapshot by category',
                    style: context.textTheme.bodySmall,
                  ),
                  const SizedBox(height: FixMateSpacing.lg),
                  AdminActivityBarChart(
                    labels: FixMateCategories.initialFour
                        .map((c) => c.label.split(' ').first)
                        .toList(),
                    values: FixMateCategories.initialFour
                        .map(
                          (c) => platform.bookings
                              .where((b) => b.categoryId == c.id)
                              .length,
                        )
                        .toList(),
                  ),
                ],
              ),
            );
            final donutCard = FixMateCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Booking Status', style: context.textTheme.titleMedium),
                  Text(
                    'Lifecycle distribution',
                    style: context.textTheme.bodySmall,
                  ),
                  const SizedBox(height: FixMateSpacing.lg),
                  AdminStatusDonutChart(
                    totalLabel: 'Bookings',
                    segments: [
                      DonutSegment(
                        'Completed',
                        completedCount,
                        FixMatePalette.success,
                      ),
                      DonutSegment(
                        'In Progress',
                        inProgressCount,
                        FixMatePalette.primary,
                      ),
                      DonutSegment(
                        'Pending',
                        pendingCount,
                        FixMatePalette.textMuted,
                      ),
                      DonutSegment(
                        'Confirmed/Other',
                        otherCount,
                        FixMatePalette.info,
                      ),
                    ],
                  ),
                ],
              ),
            );

            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: activityCard),
                  const SizedBox(width: FixMateSpacing.md),
                  Expanded(flex: 2, child: donutCard),
                ],
              );
            }
            return Column(
              children: [
                activityCard,
                const SizedBox(height: FixMateSpacing.md),
                donutCard,
              ],
            );
          },
        ),
        const SizedBox(height: FixMateSpacing.lg),

        // Quick action shortcuts
        Wrap(
          spacing: FixMateSpacing.md,
          runSpacing: FixMateSpacing.md,
          children: [
            _QuickLinkCard(
              icon: Icons.manage_accounts_outlined,
              title: 'Manage Users',
              subtitle: '$customers Customers • $providers Providers',
              onTap: () => onNavigate(2),
            ),
            _QuickLinkCard(
              icon: Icons.category_outlined,
              title: 'Service Categories',
              subtitle: '4 Locked Initial Categories',
              onTap: () => onNavigate(4),
            ),
            _QuickLinkCard(
              icon: Icons.report_problem_outlined,
              title: 'Disputes & Reports',
              subtitle: '$openDisputes Open • $pendingNoShows No-Show',
              onTap: () => onNavigate(6),
            ),
            _QuickLinkCard(
              icon: Icons.history_rounded,
              title: 'Audit Logs',
              subtitle: '${platform.auditLogs.length} Logged Actions',
              onTap: () => onNavigate(10),
            ),
          ],
        ),
        const SizedBox(height: FixMateSpacing.lg),

        // Recent bookings (read-only)
        FixMateCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recent Bookings (Read-Only Oversight)',
                      style: context.textTheme.titleMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () => onNavigate(1),
                    child: const Text('View All'),
                  ),
                ],
              ),
              const SizedBox(height: FixMateSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Booking ID')),
                    DataColumn(label: Text('Customer')),
                    DataColumn(label: Text('Provider')),
                    DataColumn(label: Text('Service')),
                    DataColumn(
                      // Flexible, so a web font that loads late cannot overflow it.
                      label: Flexible(child: Text('Approved Price')),
                    ),
                    DataColumn(label: Text('Status')),
                  ],
                  rows: recent.take(6).map((b) {
                    return DataRow(
                      cells: [
                        DataCell(Text('#${b.bookingCode}')),
                        DataCell(Text(b.customerName)),
                        DataCell(Text(b.providerName)),
                        DataCell(Text(FixMateCategories.byId(b.categoryId).label)),
                        DataCell(
                          Text(
                            b.acceptedPricePkr != null
                                ? formatPkr(b.acceptedPricePkr!)
                                : 'Pending',
                          ),
                        ),
                        DataCell(
                          FixMateStatusBadge(
                            label: b.status.label,
                            tone: bookingStatusTone(b.status),
                            compact: true,
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AdminBookingsSection extends ConsumerWidget {
  const AdminBookingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(fixMateStoreProvider).bookings;

    return ListView(
      padding: const EdgeInsets.all(FixMateSpacing.xl),
      children: [
        const FixMateDisclaimerBanner(
          icon: Icons.visibility_outlined,
          title: 'Monitoring Only',
          message:
              'Per FixMate product rules, administrators do not approve routine bookings or silently alter agreed prices.',
          tone: FixMateBannerTone.info,
        ),
        const SizedBox(height: FixMateSpacing.lg),
        FixMateCard(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Code')),
                DataColumn(label: Text('Customer')),
                DataColumn(label: Text('Provider')),
                DataColumn(label: Text('Area')),
                DataColumn(label: Text('Scheduled')),
                DataColumn(label: Text('Price')),
                DataColumn(label: Text('Status')),
              ],
              rows: bookings
                  .map(
                    (b) => DataRow(
                      cells: [
                        DataCell(Text('#${b.bookingCode}')),
                        DataCell(Text(b.customerName)),
                        DataCell(Text(b.providerName)),
                        DataCell(Text(b.areaLabel)),
                        DataCell(Text(formatDateTime(b.preferredStart))),
                        DataCell(
                          Text(
                            b.acceptedPricePkr != null
                                ? formatPkr(b.acceptedPricePkr!)
                                : '—',
                          ),
                        ),
                        DataCell(
                          FixMateStatusBadge(
                            label: b.status.label,
                            tone: bookingStatusTone(b.status),
                            compact: true,
                          ),
                        ),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
      ],
    );
  }
}

class AdminUsersSection extends ConsumerStatefulWidget {
  const AdminUsersSection({super.key, required this.roleFilter});

  final UserRole roleFilter;

  @override
  ConsumerState<AdminUsersSection> createState() => _AdminUsersSectionState();
}

class _AdminUsersSectionState extends ConsumerState<AdminUsersSection> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final admin = platform.activeUser;
    final q = _searchCtrl.text.trim().toLowerCase();

    final users = platform.users.where((u) {
      if (u.role != widget.roleFilter) return false;
      if (q.isEmpty) return true;
      return u.fullName.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          u.city.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(FixMateSpacing.xl),
      children: [
        FixMateTextField(
          hintText: 'Search ${widget.roleFilter.label.toLowerCase()} by name, email, or city...',
          prefixIcon: Icons.search_rounded,
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: FixMateSpacing.lg),
        ...users.map((u) {
          final isSuspended = u.accountStatus == AccountStatus.suspended;
          return Padding(
            padding: const EdgeInsets.only(bottom: FixMateSpacing.sm),
            child: FixMateCard(
              child: Row(
                children: [
                  FixMateAvatar(initials: u.initials, size: 46),
                  const SizedBox(width: FixMateSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(u.fullName, style: context.textTheme.titleSmall),
                        Text(
                          '${u.email} • ${u.city} • Warnings: ${u.warningCount}',
                          style: context.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  FixMateStatusBadge(
                    label: u.accountStatus.label,
                    tone: accountStatusTone(u.accountStatus),
                    compact: true,
                  ),
                  const SizedBox(width: 12),
                  FixMateButton(
                    label: isSuspended ? 'Reactivate' : 'Suspend',
                    size: FixMateButtonSize.sm,
                    variant: isSuspended
                        ? FixMateButtonVariant.secondary
                        : FixMateButtonVariant.destructive,
                    onPressed: admin == null
                        ? null
                        : () async {
                            final res = await showFixMateConfirmDialog(
                              context: context,
                              title: isSuspended
                                  ? 'Reactivate ${u.fullName}?'
                                  : 'Suspend ${u.fullName}?',
                              message: isSuspended
                                  ? 'Restores account access and records the reason in audit logs.'
                                  : 'Suspended providers stop receiving new booking requests immediately.',
                              confirmLabel:
                                  isSuspended ? 'Reactivate' : 'Suspend',
                              destructive: !isSuspended,
                              requireReason: true,
                            );
                            if (res?.confirmed == true && context.mounted) {
                              final saved = store.adminSetAccountStatus(
                                adminId: admin.id,
                                targetUserId: u.id,
                                newStatus: !isSuspended
                                    ? AccountStatus.suspended
                                    : u.isFullyVerified
                                    ? AccountStatus.active
                                    : AccountStatus.pendingVerification,
                                reason: res!.reason,
                              );
                              showFixMateSnack(
                                context,
                                saved.failure?.message ??
                                    'Account status updated & logged.',
                              );
                            }
                          },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class AdminCategoriesSection extends ConsumerWidget {
  const AdminCategoriesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final admin = platform.activeUser;

    return ListView(
      padding: const EdgeInsets.all(FixMateSpacing.xl),
      children: [
        const FixMateDisclaimerBanner(
          icon: Icons.lock_outline_rounded,
          title: 'Initial Scope Strictly Four Categories',
          message:
              'FixMate launch categories are locked to Electrician, Plumber, AC Technician, and Carpenter.',
          tone: FixMateBannerTone.info,
        ),
        const SizedBox(height: FixMateSpacing.lg),
        ...platform.categories.map((cat) {
          final spec = FixMateCategories.byId(cat.id);
          return Padding(
            padding: const EdgeInsets.only(bottom: FixMateSpacing.sm),
            child: FixMateCard(
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: spec.accentBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(spec.icon, color: spec.iconColor),
                  ),
                  const SizedBox(width: FixMateSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cat.name, style: context.textTheme.titleMedium),
                        Text(cat.description, style: context.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: cat.active,
                    onChanged: admin == null
                        ? null
                        : (v) {
                            store.adminUpdateCategory(
                              adminId: admin.id,
                              categoryId: cat.id,
                              description: cat.description,
                              active: v,
                              reason: v
                                  ? 'Re-enabled category in Admin console'
                                  : 'Temporarily paused category in Admin console',
                            );
                          },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class AdminModerationSection extends ConsumerWidget {
  const AdminModerationSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final admin = platform.activeUser;

    return ListView(
      padding: const EdgeInsets.all(FixMateSpacing.xl),
      children: [
        Text('Provider Portfolio Review', style: context.textTheme.titleLarge),
        const SizedBox(height: FixMateSpacing.sm),
        if (platform.portfolioItems.isEmpty)
          const Text('No portfolio items to review.'),
        ...platform.portfolioItems.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: FixMateSpacing.sm),
            child: FixMateCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title, style: context.textTheme.titleSmall),
                        Text(item.caption, style: context.textTheme.bodySmall),
                        const SizedBox(height: 4),
                        FixMateStatusBadge(
                          label: item.moderationStatus.label,
                          tone: moderationTone(item.moderationStatus),
                          compact: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FixMateButton(
                    label: 'Approve',
                    size: FixMateButtonSize.sm,
                    onPressed: admin == null
                        ? null
                        : () => store.adminModeratePortfolio(
                              adminId: admin.id,
                              itemId: item.id,
                              status: ModerationStatus.approved,
                              reason: 'Appropriate home repair portfolio entry',
                            ),
                  ),
                  const SizedBox(width: 6),
                  FixMateButton(
                    label: 'Remove',
                    variant: FixMateButtonVariant.destructive,
                    size: FixMateButtonSize.sm,
                    onPressed: admin == null
                        ? null
                        : () => store.adminModeratePortfolio(
                              adminId: admin.id,
                              itemId: item.id,
                              status: ModerationStatus.removed,
                              reason: 'Flagged by Admin moderation',
                            ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: FixMateSpacing.xl),
        Text('Provider Discounts Review', style: context.textTheme.titleLarge),
        const SizedBox(height: FixMateSpacing.sm),
        if (platform.discounts.isEmpty) const Text('No discounts to review.'),
        ...platform.discounts.map(
          (d) => Padding(
            padding: const EdgeInsets.only(bottom: FixMateSpacing.sm),
            child: FixMateCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(d.title, style: context.textTheme.titleSmall),
                        Text(
                          '${d.type == DiscountType.percentage ? '${d.value}%' : 'Rs. ${d.value}'} • ${d.reviewStatus.label}',
                          style: context.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  FixMateButton(
                    label: 'Approve',
                    size: FixMateButtonSize.sm,
                    onPressed: admin == null
                        ? null
                        : () => store.adminModerateDiscount(
                              adminId: admin.id,
                              discountId: d.id,
                              status: ModerationStatus.approved,
                              reason: 'Validated offer dates & value',
                            ),
                  ),
                  const SizedBox(width: 6),
                  FixMateButton(
                    label: 'Remove',
                    variant: FixMateButtonVariant.destructive,
                    size: FixMateButtonSize.sm,
                    onPressed: admin == null
                        ? null
                        : () => store.adminModerateDiscount(
                              adminId: admin.id,
                              discountId: d.id,
                              status: ModerationStatus.removed,
                              reason: 'Removed after policy review',
                            ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class AdminDisputesSection extends ConsumerWidget {
  const AdminDisputesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final admin = platform.activeUser;

    return ListView(
      padding: const EdgeInsets.all(FixMateSpacing.xl),
      children: [
        if (platform.disputes.isEmpty)
          const FixMateEmptyState(
            icon: Icons.verified_outlined,
            title: 'No Open Disputes',
            message: 'Customer complaints and payment disputes appear here.',
          )
        else
          ...platform.disputes.map(
            (d) => Padding(
              padding: const EdgeInsets.only(bottom: FixMateSpacing.md),
              child: FixMateCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '#${d.bookingCode} • ${d.category.label}',
                            style: context.textTheme.titleMedium,
                          ),
                        ),
                        FixMateStatusBadge(
                          label: d.status.label,
                          tone: disputeTone(d.status),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(d.description, style: context.textTheme.bodyMedium),
                    if (d.adminResolution != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Resolution: ${d.adminResolution}',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: FixMatePalette.primary,
                        ),
                      ),
                    ],
                    const SizedBox(height: FixMateSpacing.md),
                    Wrap(
                      spacing: 8,
                      children: [
                        FixMateButton(
                          label: 'Mark Resolved',
                          size: FixMateButtonSize.sm,
                          onPressed: admin == null
                              ? null
                              : () async {
                                  final dlg = await showFixMateConfirmDialog(
                                    context: context,
                                    title: 'Resolve Dispute',
                                    message: 'Record resolution notes for both record and reporter notification.',
                                    confirmLabel: 'Resolve',
                                    requireReason: true,
                                  );
                                  if (dlg?.confirmed == true && context.mounted) {
                                    store.adminResolveDispute(
                                      adminId: admin.id,
                                      disputeId: d.id,
                                      status: DisputeStatus.resolved,
                                      resolution: dlg!.reason,
                                    );
                                  }
                                },
                        ),
                        FixMateButton(
                          label: 'Dismiss',
                          variant: FixMateButtonVariant.secondary,
                          size: FixMateButtonSize.sm,
                          onPressed: admin == null
                              ? null
                              : () => store.adminResolveDispute(
                                    adminId: admin.id,
                                    disputeId: d.id,
                                    status: DisputeStatus.dismissed,
                                    resolution: 'Dismissed after manual review',
                                  ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class AdminNoShowsSection extends ConsumerWidget {
  const AdminNoShowsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final admin = platform.activeUser;

    return ListView(
      padding: const EdgeInsets.all(FixMateSpacing.xl),
      children: [
        const FixMateDisclaimerBanner(
          icon: Icons.gavel_outlined,
          title: 'Confirmed Finding Required Before Warning',
          message:
              'A no-show report alone is never proof. Issuing a warning increments repeat-incident history strictly after Admin confirms the finding.',
          tone: FixMateBannerTone.warning,
        ),
        const SizedBox(height: FixMateSpacing.lg),
        if (platform.noShowReports.isEmpty)
          const FixMateEmptyState(
            icon: Icons.fact_check_outlined,
            title: 'No Pending No-Show Reports',
            message: 'Submitted reports appear here for manual review.',
          )
        else
          ...platform.noShowReports.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: FixMateSpacing.md),
              child: FixMateCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '#${r.bookingCode} • Reported: ${r.reportedUserName}',
                            style: context.textTheme.titleMedium,
                          ),
                        ),
                        FixMateStatusBadge(
                          label: r.reviewStatus.label,
                          tone: noShowTone(r.reviewStatus),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Filed by ${r.reporterName} (${r.reporterRole.label})',
                      style: context.textTheme.labelSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(r.reason, style: context.textTheme.bodyMedium),
                    if (r.adminFinding != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Finding: ${r.adminFinding}',
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                    if (r.reviewStatus == NoShowReviewStatus.submitted ||
                        r.reviewStatus == NoShowReviewStatus.underReview) ...[
                      const SizedBox(height: FixMateSpacing.md),
                      Wrap(
                        spacing: 8,
                        children: [
                          FixMateButton(
                            label: 'Confirm & Issue Warning',
                            variant: FixMateButtonVariant.destructive,
                            size: FixMateButtonSize.sm,
                            onPressed: admin == null
                                ? null
                                : () async {
                                    final dlg = await showFixMateConfirmDialog(
                                      context: context,
                                      title: 'Confirm No-Show Finding',
                                      message:
                                          'A warning will be issued to ${r.reportedUserName} and logged.',
                                      confirmLabel: 'Confirm & Warn',
                                      destructive: true,
                                      requireReason: true,
                                    );
                                    if (dlg?.confirmed == true && context.mounted) {
                                      store.adminReviewNoShowReport(
                                        adminId: admin.id,
                                        reportId: r.id,
                                        findingStatus:
                                            NoShowReviewStatus.confirmed,
                                        findingNote: dlg!.reason,
                                      );
                                    }
                                  },
                          ),
                          FixMateButton(
                            label: 'Dismiss (No Warning)',
                            variant: FixMateButtonVariant.secondary,
                            size: FixMateButtonSize.sm,
                            onPressed: admin == null
                                ? null
                                : () => store.adminReviewNoShowReport(
                                      adminId: admin.id,
                                      reportId: r.id,
                                      findingStatus:
                                          NoShowReviewStatus.dismissed,
                                      findingNote: 'Insufficient evidence; dismissed without warning.',
                                    ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class AdminPaymentsSection extends ConsumerWidget {
  const AdminPaymentsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);

    return ListView(
      padding: const EdgeInsets.all(FixMateSpacing.xl),
      children: [
        const FixMateDisclaimerBanner(
          icon: Icons.account_balance_outlined,
          title: 'Payment Gateway Status: Unconfigured',
          message:
              'Cash receipt records are live. Digital online payment processors (JazzCash/Easypaisa/card) are intentionally not faked pending merchant credentials & server webhook verification.',
          tone: FixMateBannerTone.info,
        ),
        const SizedBox(height: FixMateSpacing.lg),
        FixMateCard(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Ref')),
                DataColumn(label: Text('Booking')),
                DataColumn(label: Text('Customer')),
                DataColumn(label: Text('Provider')),
                DataColumn(label: Text('Method')),
                DataColumn(label: Text('Amount')),
                DataColumn(label: Text('Status')),
              ],
              rows: platform.payments
                  .map(
                    (p) => DataRow(
                      cells: [
                        DataCell(Text(p.gatewayReference)),
                        DataCell(Text('#${p.bookingCode}')),
                        DataCell(Text(p.payerName)),
                        DataCell(Text(p.payeeName)),
                        DataCell(Text(p.method.label)),
                        DataCell(Text(formatPkr(p.amountPkr))),
                        DataCell(
                          FixMateStatusBadge(
                            label: p.status.label,
                            tone: FixMateBadgeTone.emerald,
                            compact: true,
                          ),
                        ),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
      ],
    );
  }
}

class AdminSettingsSection extends ConsumerStatefulWidget {
  const AdminSettingsSection({super.key});

  @override
  ConsumerState<AdminSettingsSection> createState() =>
      _AdminSettingsSectionState();
}

class _AdminSettingsSectionState extends ConsumerState<AdminSettingsSection> {
  /// The admin's unsaved edits. Null while the form follows the saved policy,
  /// so a policy that arrives later is never overwritten with old values.
  ConfigurablePolicy? _edited;

  ConfigurablePolicy get _draft =>
      _edited ?? ref.read(fixMateStoreProvider).policy;

  set _draft(ConfigurablePolicy value) => _edited = value;

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final admin = platform.activeUser;

    return ListView(
      padding: const EdgeInsets.all(FixMateSpacing.xl),
      children: [
        const FixMateDisclaimerBanner(
          icon: Icons.tune_rounded,
          title: 'Configurable Development Policy Values (Brief §18)',
          message:
              'Unresolved policy limits (cancellation cut-off, fees, max advance window, review edit window) remain Admin-configurable instead of hardcoded.',
          tone: FixMateBannerTone.warning,
        ),
        const SizedBox(height: FixMateSpacing.lg),
        FixMateCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Max Advance Booking Window: ${_draft.maxAdvanceBookingDays} days',
                style: context.textTheme.titleSmall,
              ),
              Slider(
                value: _draft.maxAdvanceBookingDays.toDouble(),
                min: 7,
                max: 90,
                divisions: 83,
                onChanged: (v) => setState(
                  () => _draft = _draft.copyWith(maxAdvanceBookingDays: v.round()),
                ),
              ),
              Text(
                'Cancellation Cut-off Window: ${_draft.cancellationCutoffHours} hours prior',
                style: context.textTheme.titleSmall,
              ),
              Slider(
                value: _draft.cancellationCutoffHours.toDouble(),
                min: 1,
                max: 24,
                divisions: 23,
                onChanged: (v) => setState(
                  () => _draft = _draft.copyWith(cancellationCutoffHours: v.round()),
                ),
              ),
              Text(
                'Late Cancellation Fee: ${formatPkr(_draft.cancellationFeePkr)}',
                style: context.textTheme.titleSmall,
              ),
              Slider(
                value: _draft.cancellationFeePkr.toDouble(),
                min: 0,
                max: 1000,
                divisions: 10,
                onChanged: (v) => setState(
                  () => _draft = _draft.copyWith(cancellationFeePkr: v.round()),
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dual-Confirmation Arrival Check-In'),
                subtitle: const Text(
                  'Recommended default: provider taps Arrived + customer prompted to confirm',
                ),
                value: _draft.dualCheckInConfirmationEnabled,
                onChanged: (v) => setState(
                  () => _draft =
                      _draft.copyWith(dualCheckInConfirmationEnabled: v),
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateButton(
                label: 'Save Policy Changes (Audit Logged)',
                expanded: true,
                onPressed: admin == null
                    ? null
                    : () async {
                        final result = store.adminUpdatePolicy(
                          adminId: admin.id,
                          policy: _draft,
                          reason: 'Updated configurable policy via Admin Settings',
                        );
                        // A refused online save shows its own message.
                        final saved = result.isOk && await store.lastSave;
                        if (!context.mounted || !saved) return;
                        setState(() => _edited = null);
                        showFixMateSnack(context, 'Policy saved & logged.');
                      },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AdminAuditLogsSection extends ConsumerWidget {
  const AdminAuditLogsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(fixMateStoreProvider).auditLogs;

    return ListView.builder(
      padding: const EdgeInsets.all(FixMateSpacing.xl),
      itemCount: logs.length,
      itemBuilder: (ctx, i) {
        final l = logs[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: FixMateSpacing.sm),
          child: FixMateCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    FixMateStatusBadge(
                      label: l.action,
                      tone: FixMateBadgeTone.info,
                      compact: true,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${l.entityType} • ${l.entityId}',
                        style: context.textTheme.titleSmall,
                      ),
                    ),
                    Text(
                      formatDateTime(l.createdAt),
                      style: context.textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Reason: ${l.reason}', style: context.textTheme.bodySmall),
                Text(
                  'Change: ${l.beforeAfter} • Actor: ${l.adminName}',
                  style: context.textTheme.labelSmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: FixMateCard(
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: FixMateRadius.mdAll,
              ),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.textTheme.labelSmall),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleLarge?.copyWith(
                      color: context.fmColors.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickLinkCard extends StatelessWidget {
  const _QuickLinkCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      child: FixMateCard(
        onTap: onTap,
        padding: const EdgeInsets.all(FixMateSpacing.md),
        child: Row(
          children: [
            Icon(icon, color: context.fmColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.textTheme.titleSmall),
                  Text(subtitle, style: context.textTheme.labelSmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
