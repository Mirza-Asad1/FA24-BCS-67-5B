import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../domain/services/business_rules.dart';
import '../../../../shared/contact_launcher.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';

/// Professional Profile screen matching reference screen 4 (PDF Page 2).
/// Displays About / Portfolio (clearly labeled provider-submitted) / Reviews,
/// pricing breakdown, service area, advance booking window, favorite action,
/// and strict phone-reveal gating (only after submitting a booking request).
class ProviderProfileScreen extends ConsumerStatefulWidget {
  const ProviderProfileScreen({super.key, required this.providerId});

  final String providerId;

  @override
  ConsumerState<ProviderProfileScreen> createState() =>
      _ProviderProfileScreenState();
}

class _ProviderProfileScreenState extends ConsumerState<ProviderProfileScreen> {
  int _selectedTab = 0; // 0: About, 1: Portfolio, 2: Reviews

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final activeUser = platform.activeUser;
    final profile = platform.providerProfiles
        .where((p) => p.userId == widget.providerId)
        .firstOrNull;
    final providerUser = platform.users
        .where((u) => u.id == widget.providerId)
        .firstOrNull;

    if (profile == null || providerUser == null) {
      return Scaffold(
        appBar: const FixMateAppBar(title: Text('Provider Profile')),
        body: const Center(
          child: FixMateErrorState(
            title: 'Provider Not Found',
            message: 'This profile is no longer available.',
          ),
        ),
      );
    }

    final colors = context.fmColors;
    final category = FixMateCategories.byId(profile.categoryId);
    final isFav = (platform.favoriteMap[activeUser?.id ?? ''] ?? const [])
        .contains(profile.userId);
    final portfolio = platform.portfolioItems
        .where(
          (item) =>
              item.providerId == profile.userId &&
              item.moderationStatus != ModerationStatus.removed,
        )
        .toList();
    final reviews = platform.reviews
        .where(
          (r) =>
              r.providerId == profile.userId &&
              r.moderationStatus != ModerationStatus.removed,
        )
        .toList();
    final activeDiscounts = platform.discounts
        .where(
          (d) =>
              d.providerId == profile.userId &&
              d.active &&
              d.reviewStatus == ModerationStatus.approved,
        )
        .toList();

    final canReceive = BookingRules.canProviderReceiveRequests(
      providerUser,
      profile,
    );
    final canRevealPhone =
        activeUser != null &&
        BookingRules.canRevealProviderPhone(
          viewerId: activeUser.id,
          viewerRole: activeUser.role,
          providerId: profile.userId,
          allBookings: platform.bookings,
        );

    return Scaffold(
      appBar: FixMateAppBar(
        glass: true,
        title: const Text('Professional Profile'),
        actions: [
          FixMateCircleIconButton(
            icon: isFav
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            iconColor: isFav ? colors.error : colors.textPrimary,
            tooltip: isFav ? 'Remove from favorites' : 'Save to favorites',
            onPressed: () {
              if (activeUser == null) return;
              store.toggleFavorite(
                customerId: activeUser.id,
                providerId: profile.userId,
              );
            },
          ),
        ],
      ),
      body: FixMateAmbientBackdrop(
        child: Stack(
          children: [
            FixMateResponsiveContainer(
              maxWidth: 680,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  FixMateSpacing.lg,
                  FixMateSpacing.md,
                  FixMateSpacing.lg,
                  120,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: FixMateSpacing.sm,
                    ),
                    child: Column(
                      children: [
                        FixMateAvatar(
                          initials: profile.initials,
                          size: 108,
                          startColor: Color(profile.avatarStartHex),
                          endColor: Color(profile.avatarEndHex),
                          showOnlineDot: true,
                          isOnline: profile.isOnline && canReceive,
                        ),
                        const SizedBox(height: FixMateSpacing.md),
                        Text(
                          profile.displayName,
                          textAlign: TextAlign.center,
                          style: context.textTheme.headlineMedium?.copyWith(
                            color: colors.secondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.star_rounded,
                              size: 18,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${profile.ratingAggregate.toStringAsFixed(1)} (${profile.reviewCount} reviews)',
                              style: context.textTheme.titleSmall,
                            ),
                            Text(
                              ' • ${profile.completedJobsCount} jobs',
                              style: context.textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${category.label} • ${profile.primaryArea}, ${profile.city} (${profile.distanceKm.toStringAsFixed(1)} km)',
                          style: context.textTheme.bodySmall,
                        ),
                        const SizedBox(height: FixMateSpacing.sm + 2),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            if (providerUser.isFullyVerified)
                              const FixMateStatusBadge(
                                label: 'Verified Email',
                                tone: FixMateBadgeTone.emerald,
                                icon: Icons.verified_user_outlined,
                              ),
                            if (!canReceive)
                              const FixMateStatusBadge(
                                label: 'Currently Unavailable',
                                tone: FixMateBadgeTone.error,
                              )
                            else
                              FixMateStatusBadge(
                                label: profile.isOnline
                                    ? 'Online Now'
                                    : 'Offline',
                                tone: profile.isOnline
                                    ? FixMateBadgeTone.emerald
                                    : FixMateBadgeTone.neutral,
                                showDot: true,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: FixMateSpacing.md),

                  // Tabs: About | Portfolio | Reviews
                  GlassSurface(
                    borderRadius: FixMateRadius.pillAll,
                    blurSigma: 10,
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        _TabPill(
                          label: 'About',
                          selected: _selectedTab == 0,
                          onTap: () => setState(() => _selectedTab = 0),
                        ),
                        _TabPill(
                          label: 'Portfolio (${portfolio.length})',
                          selected: _selectedTab == 1,
                          onTap: () => setState(() => _selectedTab = 1),
                        ),
                        _TabPill(
                          label: 'Reviews (${reviews.length})',
                          selected: _selectedTab == 2,
                          onTap: () => setState(() => _selectedTab = 2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: FixMateSpacing.md),

                  if (_selectedTab == 0) ...[
                    FixMateCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('About', style: context.textTheme.titleMedium),
                          const SizedBox(height: 6),
                          Text(
                            profile.description,
                            style: context.textTheme.bodyMedium?.copyWith(
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          Text(
                            'Skills & Specializations',
                            style: context.textTheme.titleSmall,
                          ),
                          const SizedBox(height: FixMateSpacing.xs + 2),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: profile.skills
                                .map(
                                  (s) => FixMateStatusBadge(
                                    label: s,
                                    tone: FixMateBadgeTone.emerald,
                                    compact: true,
                                  ),
                                )
                                .toList(),
                          ),
                          const Divider(height: 28),
                          Row(
                            children: [
                              Expanded(
                                child: _StatMini(
                                  icon: Icons.work_outline_rounded,
                                  label: 'Experience',
                                  value: '${profile.experienceYears} Years',
                                ),
                              ),
                              Expanded(
                                child: _StatMini(
                                  icon: Icons.payments_outlined,
                                  label: 'Starting Charge',
                                  value: formatPkr(profile.startingChargePkr),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          Row(
                            children: [
                              Expanded(
                                child: _StatMini(
                                  icon: Icons.home_repair_service_outlined,
                                  label: 'Visit / Inspection',
                                  value: formatPkr(profile.visitFeePkr),
                                ),
                              ),
                              Expanded(
                                child: _StatMini(
                                  icon: Icons.event_available_outlined,
                                  label: 'Advance Window',
                                  value:
                                      'Up to ${profile.maxAdvanceBookingDays} days',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          Text(
                            'Additional Work Pricing',
                            style: context.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile.additionalWorkNote,
                            style: context.textTheme.bodySmall,
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          Text(
                            'Service Areas (Radius ${profile.serviceRadiusKm.round()} km)',
                            style: context.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            profile.serviceAreas.join(' • '),
                            style: context.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (activeDiscounts.isNotEmpty) ...[
                      const SizedBox(height: FixMateSpacing.md),
                      ...activeDiscounts.map(
                        (d) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: FixMateDisclaimerBanner(
                            icon: Icons.local_offer_outlined,
                            title: d.title,
                            message: d.type == DiscountType.percentage
                                ? '${d.value}% offer • Valid until ${formatDateShort(d.endAt)}'
                                : 'Rs. ${d.value} off • Valid until ${formatDateShort(d.endAt)}',
                            tone: FixMateBannerTone.emerald,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: FixMateSpacing.md),
                    if (canRevealPhone && providerUser.phone.isNotEmpty)
                      FixMateCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.phone_in_talk_outlined,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Direct Contact Unlocked (${providerUser.phone})',
                                    style: context.textTheme.titleSmall,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Direct calls or WhatsApp messages do NOT confirm a booking.',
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
                                          'Phone dialer unavailable on this device: ${providerUser.phone}',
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
                                              'Hi ${profile.displayName}, reaching out regarding my FixMate request.',
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      )
                    else
                      const FixMateDisclaimerBanner(
                        icon: Icons.lock_outline_rounded,
                        title: 'Phone Number Hidden Until Request',
                        message: 'For privacy and trust, Call and WhatsApp actions unlock immediately after you submit a booking request to this provider.',
                        tone: FixMateBannerTone.info,
                      ),
                  ] else if (_selectedTab == 1) ...[
                    const FixMateDisclaimerBanner(
                      icon: Icons.photo_library_outlined,
                      title: 'Provider-Submitted Images',
                      message: 'Portfolio entries are uploaded directly by the provider and are not independently verified professional credentials.',
                      tone: FixMateBannerTone.warning,
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    if (portfolio.isEmpty)
                      const FixMateEmptyState(
                        icon: Icons.photo_outlined,
                        title: 'No Portfolio Items Yet',
                        message:
                            'Portfolio entries are optional for providers.',
                      )
                    else
                      ...portfolio.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(
                            bottom: FixMateSpacing.md,
                          ),
                          child: PortfolioVisualCard(item: item),
                        ),
                      ),
                  ] else ...[
                    if (reviews.isEmpty)
                      const FixMateEmptyState(
                        icon: Icons.rate_review_outlined,
                        title: 'No Reviews Yet',
                        message: 'Only customers with completed bookings can submit a review.',
                      )
                    else
                      ...reviews.map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(
                            bottom: FixMateSpacing.sm,
                          ),
                          child: FixMateCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        r.customerName,
                                        style: context.textTheme.titleSmall,
                                      ),
                                    ),
                                    Row(
                                      children: List.generate(
                                        5,
                                        (idx) => Icon(
                                          idx < r.rating
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          size: 16,
                                          color: colors.accent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  r.comment,
                                  style: context.textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  formatDateShort(r.createdAt),
                                  style: context.textTheme.labelSmall,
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
            const Positioned(left: 0, right: 0, bottom: 0, child: BottomFade()),
          ],
        ),
      ),
      extendBody: true,
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: FixMateButton(
                label: canReceive ? 'Book Now' : 'Provider Unavailable',
                size: FixMateButtonSize.lg,
                trailingIcon: canReceive ? Icons.arrow_forward_rounded : null,
                expanded: true,
                onPressed: canReceive
                    ? () => context.push('/customer/book/${profile.userId}')
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: FixMateRadius.pillAll,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? colors.primary : Colors.transparent,
            borderRadius: FixMateRadius.pillAll,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelMedium?.copyWith(
              color: selected ? FixMatePalette.onPrimary : colors.textSecondary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  const _StatMini({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    return Row(
      children: [
        Icon(icon, size: 20, color: colors.accentDark),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: context.textTheme.labelSmall),
              Text(value, style: context.textTheme.titleSmall),
            ],
          ),
        ),
      ],
    );
  }
}
