import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/location/location_service.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/entities/entities.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';
import '../../../../shared/current_location_button.dart';
import '../widgets/provider_profile_card.dart';

enum _HomeSort { distance, rating, price }

/// Actual FixMate Customer Home Dashboard matching the approved reference
/// composition (PDF Page 2, screen 2) connected directly to the live store.
class CustomerHomeScreen extends ConsumerStatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  ConsumerState<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends ConsumerState<CustomerHomeScreen> {
  final _searchCtrl = TextEditingController();
  ServiceCategoryId? _selectedCategory;
  _HomeSort _sort = _HomeSort.distance;
  bool _availableOnly = false;
  String? _selectedAddressId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _openLocationSheet() {
    final platform = ref.read(fixMateStoreProvider);
    final user = platform.activeUser;
    if (user == null) return;
    final store = ref.read(fixMateStoreProvider.notifier);
    final userAddresses =
        platform.addresses.where((a) => a.ownerId == user.id).toList();
    final labelCtrl = TextEditingController();
    final areaCtrl = TextEditingController();
    final streetCtrl = TextEditingController();
    bool showManual = false;
    CurrentPlace? found;

    showFixMateGlassSheet<void>(
      context: context,
      title: 'Your Service Location',
      subtitle: 'Use your current location, a saved address, or type one',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: FixMateButton(
                    label: showManual ? 'Saved Addresses' : 'Add Address',
                    icon: showManual
                        ? Icons.bookmark_outline_rounded
                        : Icons.add_location_alt_outlined,
                    size: FixMateButtonSize.sm,
                    onPressed: () => setSheet(() => showManual = !showManual),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CurrentLocationButton(
                    onFound: (place) => setSheet(() {
                      showManual = true;
                      found = place;
                      areaCtrl.text = place.area;
                      streetCtrl.text = place.address;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: FixMateSpacing.md),
            if (showManual) ...[
              FixMateTextField(
                label: 'Label',
                hintText: 'Home, Office, Shop',
                controller: labelCtrl,
              ),
              const SizedBox(height: FixMateSpacing.sm),
              FixMateTextField(
                label: 'Area / Sector',
                hintText: 'Johar Town',
                controller: areaCtrl,
              ),
              const SizedBox(height: FixMateSpacing.sm),
              FixMateTextField(
                label: 'Complete Street Address',
                hintText: 'House 12, Block F, Johar Town, Lahore',
                controller: streetCtrl,
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateButton(
                label: 'Save Address',
                expanded: true,
                onPressed: () {
                  final res = store.addSavedAddress(
                    ownerId: user.id,
                    label: labelCtrl.text,
                    area: areaCtrl.text,
                    city: switch (found?.city) {
                      final city? when city.isNotEmpty => city,
                      _ => user.city,
                    },
                    formattedAddress: streetCtrl.text,
                    latitude: found?.latitude,
                    longitude: found?.longitude,
                  );
                  if (res.isOk) {
                    setState(() => _selectedAddressId = res.value!.id);
                    Navigator.of(ctx).pop();
                    showFixMateSnack(context, 'Address saved.');
                  } else {
                    showFixMateSnack(ctx, res.failure!.message, isError: true);
                  }
                },
              ),
            ] else ...[
              ...userAddresses.map((addr) {
                final selected =
                    addr.id == (_selectedAddressId ?? userAddresses.firstOrNull?.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FixMateCard(
                    padding: const EdgeInsets.all(FixMateSpacing.md),
                    borderColor:
                        selected ? context.fmColors.primary : context.fmColors.border,
                    onTap: () {
                      setState(() => _selectedAddressId = addr.id);
                      Navigator.of(ctx).pop();
                    },
                    child: Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          color: selected
                              ? context.fmColors.primary
                              : context.fmColors.textMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(addr.label, style: ctx.textTheme.titleSmall),
                              Text(
                                addr.formattedAddress,
                                style: ctx.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (selected)
                          Icon(
                            Icons.check_circle_rounded,
                            color: context.fmColors.primary,
                            size: 20,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final user = platform.activeUser;
    final colors = context.fmColors;

    final userAddresses =
        platform.addresses.where((a) => a.ownerId == (user?.id ?? '')).toList();
    final activeAddr = userAddresses
            .where((a) => a.id == _selectedAddressId)
            .firstOrNull ??
        userAddresses.where((a) => a.isDefault).firstOrNull ??
        userAddresses.firstOrNull;
    final locationLabel = activeAddr?.shortLocation ?? '${user?.city ?? "Lahore"}, Pakistan';

    final unreadCount = platform.notifications
        .where((n) => n.userId == user?.id && !n.isRead)
        .length;
    final favIds =
        Set<String>.from(platform.favoriteMap[user?.id ?? ''] ?? const []);
    final q = _searchCtrl.text.trim().toLowerCase();

    final providers = platform.providerProfiles.where((p) {
      final pu = platform.users.where((u) => u.id == p.userId).firstOrNull;
      if (pu == null || pu.accountStatus == AccountStatus.suspended) return false;
      final catActive = platform.categories
              .where((c) => c.id == p.categoryId)
              .firstOrNull
              ?.active ??
          true;
      if (!catActive) return false;
      if (_selectedCategory != null && p.categoryId != _selectedCategory) {
        return false;
      }
      if (_availableOnly && !p.isOnline) return false;
      if (q.isEmpty) return true;
      final catLabel = FixMateCategories.byId(p.categoryId).label.toLowerCase();
      return p.displayName.toLowerCase().contains(q) ||
          catLabel.contains(q) ||
          p.primaryArea.toLowerCase().contains(q) ||
          p.skills.any((s) => s.toLowerCase().contains(q));
    }).toList();

    switch (_sort) {
      case _HomeSort.distance:
        providers.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      case _HomeSort.rating:
        providers.sort((a, b) => b.ratingAggregate.compareTo(a.ratingAggregate));
      case _HomeSort.price:
        providers.sort(
          (a, b) => a.startingChargePkr.compareTo(b.startingChargePkr),
        );
    }

    final pendingPriceBooking = platform.bookings.where((b) {
      if (b.customerId != user?.id) return false;
      return platform.priceProposals.any(
        (p) => p.bookingId == b.id && p.status == ProposalStatus.pending,
      );
    }).firstOrNull;

    int availableIn(ServiceCategoryId id) => platform.providerProfiles
        .where(
          (p) =>
              p.categoryId == id &&
              p.isOnline &&
              platform.users.any(
                (u) =>
                    u.id == p.userId &&
                    u.accountStatus != AccountStatus.suspended,
              ),
        )
        .length;

    final activeBooking = (platform.bookings
            .where((b) => b.customerId == user?.id && b.status.occupiesSchedule)
            .toList()
          ..sort((a, b) => a.preferredStart.compareTo(b.preferredStart)))
        .firstOrNull;

    final displayed =
        (_selectedCategory != null || q.isNotEmpty) ? providers : providers.take(3).toList();

    return FixMateAmbientBackdrop(
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _TopHeaderDelegate(
              greeting: _greetingText(),
              name: user?.fullName ?? '',
              initials: user?.initials ?? '',
              unreadCount: unreadCount,
              topInset: MediaQuery.paddingOf(context).top,
              onTapNotifications: () => context.push('/customer/notifications'),
            ),
          ),
          SliverToBoxAdapter(
            child: FixMateResponsiveContainer(
              maxWidth: 680,
              padding: const EdgeInsets.fromLTRB(
                FixMateSpacing.lg,
                FixMateSpacing.sm,
                FixMateSpacing.lg,
                114,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'What needs fixing today?',
                    style: context.textTheme.displaySmall?.copyWith(
                      letterSpacing: -0.9,
                    ),
                  ),
                  if (!ref.watch(firebaseModeProvider)) ...[
                    const SizedBox(height: FixMateSpacing.sm),
                    const FixMateStatusBadge(
                      label: 'Demo Data',
                      tone: FixMateBadgeTone.gold,
                      compact: true,
                    ),
                  ],
                  const SizedBox(height: FixMateSpacing.lg),

                  // Search with the service location inside, plus the full
                  // Discover filters.
                  FixMateCard(
                    borderRadius: FixMateRadius.pillAll,
                    padding: const EdgeInsets.all(5),
                    child: Row(
                      children: [
                        _LocationChip(
                          label: locationLabel.split(',').first,
                          onTap: _openLocationSheet,
                        ),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (val) => context.push(
                              '/customer/discover?q=${Uri.encodeComponent(val)}',
                            ),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              filled: false,
                              isDense: true,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              hintText: 'Search a service',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: FixMateSpacing.md,
                                vertical: 14,
                              ),
                              suffixIcon: _searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() {});
                                      },
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        FixMateCircleIconButton(
                          icon: Icons.tune_rounded,
                          tooltip: 'Filter and sort',
                          size: 46,
                          onPressed: () {
                            final cat = _selectedCategory?.name ?? '';
                            context.push(
                              '/customer/discover?category=$cat&q=${Uri.encodeComponent(_searchCtrl.text)}',
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // Entry point to the AI Smart Service Finder
                  const SizedBox(height: FixMateSpacing.md),
                  FixMateCard(
                    key: const Key('homeAiFinderCard'),
                    gradient: FixMatePalette.aiGradient,
                    padding: const EdgeInsets.all(FixMateSpacing.lg),
                    onTap: () => context.push('/customer/ai-finder'),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: colors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            color: FixMatePalette.onPrimary,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AI Smart Service Finder',
                                style: context.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Not sure who to call? Describe the problem.',
                                style: context.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: colors.textPrimary,
                          size: 20,
                        ),
                      ],
                    ),
                  ),

                  // Actionable banner if customer has a pending price proposal
                  if (pendingPriceBooking != null) ...[
                    const SizedBox(height: FixMateSpacing.md),
                    FixMateHeroCard(
                      padding: const EdgeInsets.all(FixMateSpacing.md),
                      onTap: () => context.push(
                        '/customer/price-approval/${pendingPriceBooking.id}',
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: FixMatePalette.accent.withValues(alpha: 0.22),
                              borderRadius: FixMateRadius.smAll,
                            ),
                            child: const Icon(
                              Icons.receipt_long_rounded,
                              color: FixMatePalette.accent,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Price Proposal Ready (#${pendingPriceBooking.bookingCode})',
                                  style: context.textTheme.titleSmall?.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  'Tap to review & approve ${pendingPriceBooking.providerName}\'s quote',
                                  style: context.textTheme.labelSmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: FixMatePalette.accent,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: FixMateSpacing.xl),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Expert Services',
                          style: context.textTheme.headlineSmall,
                        ),
                      ),
                      if (_selectedCategory != null)
                        TextButton(
                          onPressed: () =>
                              setState(() => _selectedCategory = null),
                          child: const Text('Show All'),
                        ),
                    ],
                  ),
                  const SizedBox(height: FixMateSpacing.sm),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: FixMateCategories.initialFour.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: FixMateSpacing.md,
                      mainAxisSpacing: FixMateSpacing.md,
                      mainAxisExtent: 136,
                    ),
                    itemBuilder: (ctx, i) {
                      final cat = FixMateCategories.initialFour[i];
                      final selected = _selectedCategory == cat.id;
                      return _CategoryGlassTile(
                        category: cat,
                        selected: selected,
                        availableCount: availableIn(cat.id),
                        onTap: () => setState(
                          () => _selectedCategory =
                              _selectedCategory == cat.id ? null : cat.id,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: FixMateSpacing.xl),

                  if (activeBooking != null) ...[
                    Text(
                      'Active Booking',
                      style: context.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    _ActiveBookingCard(booking: activeBooking),
                    const SizedBox(height: FixMateSpacing.xl),
                  ],

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FixMateFilterChip(
                          label: 'Nearest',
                          icon: Icons.near_me_outlined,
                          selected: _sort == _HomeSort.distance,
                          onTap: () => setState(() => _sort = _HomeSort.distance),
                        ),
                        const SizedBox(width: 8),
                        FixMateFilterChip(
                          label: 'Top Rated',
                          icon: Icons.star_outline_rounded,
                          selected: _sort == _HomeSort.rating,
                          onTap: () => setState(() => _sort = _HomeSort.rating),
                        ),
                        const SizedBox(width: 8),
                        FixMateFilterChip(
                          label: 'Lowest Price',
                          icon: Icons.payments_outlined,
                          selected: _sort == _HomeSort.price,
                          onTap: () => setState(() => _sort = _HomeSort.price),
                        ),
                        const SizedBox(width: 8),
                        FixMateFilterChip(
                          label: 'Available Now',
                          icon: Icons.check_circle_outline_rounded,
                          selected: _availableOnly,
                          onTap: () => setState(
                            () => _availableOnly = !_availableOnly,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: FixMateSpacing.xl),

                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                _selectedCategory == null
                                    ? 'Nearby Professionals'
                                    : '${FixMateCategories.byId(_selectedCategory!).label}s Nearby',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.headlineSmall,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primarySoft,
                                borderRadius: FixMateRadius.pillAll,
                              ),
                              child: Text(
                                '${providers.length}',
                                style: context.textTheme.labelSmall?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          final cat = _selectedCategory?.name ?? '';
                          context.push('/customer/discover?category=$cat');
                        },
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: FixMateSpacing.sm),

                  if (displayed.isEmpty)
                    FixMateEmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No Matching Professionals',
                      message:
                          'Try clearing your search term or relaxing filters.',
                      actionLabel: 'Reset',
                      onAction: () {
                        _searchCtrl.clear();
                        setState(() {
                          _selectedCategory = null;
                          _availableOnly = false;
                        });
                      },
                    )
                  else
                    ...displayed.map((p) {
                      final pu = platform.users
                          .where((u) => u.id == p.userId)
                          .firstOrNull;
                      final disc = platform.discounts
                          .where(
                            (d) =>
                                d.providerId == p.userId &&
                                d.active &&
                                d.reviewStatus == ModerationStatus.approved,
                          )
                          .firstOrNull;
                      final isFav = favIds.contains(p.userId);
                      return Padding(
                        padding:
                            const EdgeInsets.only(bottom: FixMateSpacing.md),
                        child: ProviderProfileCard(
                          profile: p,
                          accountUser: pu,
                          activeDiscount: disc,
                          isFavorite: isFav,
                          onTap: () =>
                              context.push('/customer/provider/${p.userId}'),
                          onToggleFavorite: () {
                            if (user == null) return;
                            store.toggleFavorite(
                              customerId: user.id,
                              providerId: p.userId,
                            );
                            showFixMateSnack(
                              context,
                              isFav
                                  ? 'Removed ${p.displayName} from Favorites'
                                  : 'Saved ${p.displayName} to Favorites',
                            );
                          },
                        ),
                      );
                    }),

                  const SizedBox(height: FixMateSpacing.md),
                  const FixMateDisclaimerBanner(
                    icon: Icons.info_outline_rounded,
                    title: 'Emergency Safety Notice',
                    message:
                        'FixMate is not an emergency-response service. For fire, gas leaks, or serious electrical danger, contact local emergency services immediately.',
                    tone: FixMateBannerTone.warning,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _TopHeaderDelegate({
    required this.greeting,
    required this.name,
    required this.initials,
    required this.unreadCount,
    required this.topInset,
    required this.onTapNotifications,
  });

  final String greeting;
  final String name;
  final String initials;
  final int unreadCount;

  /// Status bar height. It is part of the header, so the row keeps its full
  /// height on phones with a notch.
  final double topInset;
  final VoidCallback onTapNotifications;

  @override
  double get minExtent => 72 + topInset;

  @override
  double get maxExtent => 72 + topInset;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final row = Padding(
      padding: EdgeInsets.only(top: topInset),
      child: FixMateResponsiveContainer(
        maxWidth: 680,
        padding: const EdgeInsets.symmetric(horizontal: FixMateSpacing.lg),
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              FixMateAvatar(initials: initials, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(greeting, style: context.textTheme.bodySmall),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              FixMateCircleIconButton(
                icon: Icons.notifications_none_rounded,
                badgeCount: unreadCount,
                tooltip: 'Notifications',
                onPressed: onTapNotifications,
              ),
            ],
          ),
        ),
      ),
    );

    if (shrinkOffset <= 4 && !overlaps) return row;
    return GlassSurface(
      borderRadius: BorderRadius.zero,
      tintColor: FixMatePalette.background,
      borderColor: Colors.transparent,
      shadows: null,
      child: row,
    );
  }

  @override
  bool shouldRebuild(covariant _TopHeaderDelegate oldDelegate) =>
      greeting != oldDelegate.greeting ||
      name != oldDelegate.name ||
      initials != oldDelegate.initials ||
      topInset != oldDelegate.topInset ||
      unreadCount != oldDelegate.unreadCount;
}

/// Current service location, inside the search bar.
class _LocationChip extends StatelessWidget {
  const _LocationChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Service location: $label',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: FixMateRadius.pillAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: FixMateRadius.pillAll,
          child: Container(
            height: 46,
            constraints: const BoxConstraints(maxWidth: 142),
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_on_outlined, size: 18),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The customer's next confirmed or running job.
class _ActiveBookingCard extends StatelessWidget {
  const _ActiveBookingCard({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final category = FixMateCategories.byId(booking.categoryId);
    return FixMateCard(
      gradient: FixMatePalette.activeJobGradient,
      padding: const EdgeInsets.all(18),
      onTap: () => context.push('/customer/booking/${booking.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  booking.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.titleLarge,
                ),
              ),
              const SizedBox(width: 10),
              FixMateStatusBadge(
                label: booking.status.label,
                tone: bookingStatusTone(booking.status),
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            formatDateTime(booking.preferredStart),
            style: context.textTheme.bodySmall,
          ),
          const SizedBox(height: FixMateSpacing.md),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: category.accentBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(category.icon, size: 19, color: category.iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  booking.providerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.titleSmall,
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, size: 20),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryGlassTile extends StatelessWidget {
  const _CategoryGlassTile({
    required this.category,
    required this.selected,
    required this.availableCount,
    required this.onTap,
  });

  final ServiceCategorySpec category;
  final bool selected;
  final int availableCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    return Semantics(
      button: true,
      selected: selected,
      child: FixMateCard(
        onTap: onTap,
        borderColor: selected ? colors.primary : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: selected ? colors.primary : category.accentBg,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
              ),
              child: Icon(
                category.icon,
                size: 22,
                color: selected ? FixMatePalette.onPrimary : category.iconColor,
              ),
            ),
            const Spacer(),
            Text(
              category.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.titleMedium,
            ),
            const SizedBox(height: 2),
            Text(
              '$availableCount available',
              style: context.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
