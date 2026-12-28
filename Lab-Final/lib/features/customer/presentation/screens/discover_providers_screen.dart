import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../widgets/provider_profile_card.dart';

enum _DiscoverSort { distance, rating, price, experience }

/// Discover Professionals screen matching reference screen 3 (PDF Page 2).
/// Supports category, search, Distance / Rating / Price / Experience / Availability
/// filtering & sorting, plus an honest service-area coverage view (no fake live map).
class DiscoverProvidersScreen extends ConsumerStatefulWidget {
  const DiscoverProvidersScreen({
    super.key,
    this.initialCategory,
    this.initialQuery = '',
  });

  final ServiceCategoryId? initialCategory;
  final String initialQuery;

  @override
  ConsumerState<DiscoverProvidersScreen> createState() =>
      _DiscoverProvidersScreenState();
}

class _DiscoverProvidersScreenState
    extends ConsumerState<DiscoverProvidersScreen> {
  late final TextEditingController _searchCtrl;
  ServiceCategoryId? _category;
  _DiscoverSort _sort = _DiscoverSort.distance;
  bool _availableOnly = false;
  double _maxDistanceKm = 20;
  double _minRating = 0;
  int _minExperience = 0;
  bool _coverageView = false;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    _searchCtrl = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAdvancedFilters() {
    showFixMateGlassSheet<void>(
      context: context,
      title: 'Refine Results',
      subtitle: 'Distance, rating, experience & availability',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Max Distance: ${_maxDistanceKm.round()} km',
              style: ctx.textTheme.titleSmall,
            ),
            Slider(
              value: _maxDistanceKm,
              min: 2,
              max: 25,
              divisions: 23,
              activeColor: ctx.fmColors.primary,
              onChanged: (v) => setSheet(() => _maxDistanceKm = v),
            ),
            Text(
              'Minimum Rating: ${_minRating == 0 ? 'Any' : '${_minRating.toStringAsFixed(1)}★'}',
              style: ctx.textTheme.titleSmall,
            ),
            Wrap(
              spacing: 8,
              children: [0.0, 4.0, 4.5, 4.8]
                  .map(
                    (r) => FixMateFilterChip(
                      label: r == 0 ? 'Any' : '$r+',
                      selected: _minRating == r,
                      onTap: () => setSheet(() => _minRating = r),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: FixMateSpacing.md),
            Text(
              'Minimum Experience: ${_minExperience == 0 ? 'Any' : '$_minExperience yrs'}',
              style: ctx.textTheme.titleSmall,
            ),
            Wrap(
              spacing: 8,
              children: [0, 3, 5, 8]
                  .map(
                    (e) => FixMateFilterChip(
                      label: e == 0 ? 'Any' : '$e+ yrs',
                      selected: _minExperience == e,
                      onTap: () => setSheet(() => _minExperience = e),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: FixMateSpacing.md),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Available / Online Only'),
              value: _availableOnly,
              onChanged: (v) => setSheet(() => _availableOnly = v),
            ),
            const SizedBox(height: FixMateSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: FixMateButton(
                    label: 'Reset',
                    variant: FixMateButtonVariant.secondary,
                    onPressed: () {
                      setState(() {
                        _maxDistanceKm = 20;
                        _minRating = 0;
                        _minExperience = 0;
                        _availableOnly = false;
                        _category = null;
                        _sort = _DiscoverSort.distance;
                      });
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
                const SizedBox(width: FixMateSpacing.sm),
                Expanded(
                  flex: 2,
                  child: FixMateButton(
                    label: 'Apply Filters',
                    onPressed: () {
                      setState(() {});
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final activeUser = platform.activeUser;
    final favIds =
        Set<String>.from(platform.favoriteMap[activeUser?.id ?? ''] ?? const []);
    final colors = context.fmColors;
    final q = _searchCtrl.text.trim().toLowerCase();

    final providers = platform.providerProfiles.where((p) {
      final user = platform.users.where((u) => u.id == p.userId).firstOrNull;
      if (user == null || user.accountStatus == AccountStatus.suspended) {
        return false;
      }
      final catActive = platform.categories
          .where((c) => c.id == p.categoryId)
          .firstOrNull
          ?.active ?? true;
      if (!catActive) return false;
      if (_category != null && p.categoryId != _category) return false;
      if (_availableOnly && !p.isOnline) return false;
      if (p.distanceKm > _maxDistanceKm) return false;
      if (p.ratingAggregate < _minRating) return false;
      if (p.experienceYears < _minExperience) return false;
      if (q.isEmpty) return true;
      final catLabel = FixMateCategories.byId(p.categoryId).label.toLowerCase();
      return p.displayName.toLowerCase().contains(q) ||
          catLabel.contains(q) ||
          p.primaryArea.toLowerCase().contains(q) ||
          p.serviceAreas.any((a) => a.toLowerCase().contains(q)) ||
          p.skills.any((s) => s.toLowerCase().contains(q));
    }).toList();

    switch (_sort) {
      case _DiscoverSort.distance:
        providers.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      case _DiscoverSort.rating:
        providers.sort((a, b) => b.ratingAggregate.compareTo(a.ratingAggregate));
      case _DiscoverSort.price:
        providers.sort(
          (a, b) => a.startingChargePkr.compareTo(b.startingChargePkr),
        );
      case _DiscoverSort.experience:
        providers.sort(
          (a, b) => b.experienceYears.compareTo(a.experienceYears),
        );
    }

    return Scaffold(
      appBar: FixMateAppBar(
        glass: true,
        title: const Text('Professionals'),
        actions: [
          FixMateCircleIconButton(
            icon: _coverageView ? Icons.list_rounded : Icons.map_outlined,
            tooltip: _coverageView ? 'List View' : 'Area Coverage View',
            onPressed: () => setState(() => _coverageView = !_coverageView),
          ),
        ],
      ),
      body: FixMateAmbientBackdrop(
        child: FixMateResponsiveContainer(
          maxWidth: 720,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  FixMateSpacing.lg,
                  FixMateSpacing.md,
                  FixMateSpacing.lg,
                  FixMateSpacing.sm,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: GlassSurface(
                            borderRadius: FixMateRadius.pillAll,
                            blurSigma: 12,
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  color: colors.primary,
                                ),
                                hintText: 'Search electrician, plumber, area...',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: FixMateSpacing.sm),
                        FixMateCircleIconButton(
                          icon: Icons.tune_rounded,
                          tooltip: 'Advanced filters',
                          size: 48,
                          onPressed: _openAdvancedFilters,
                        ),
                      ],
                    ),
                    const SizedBox(height: FixMateSpacing.sm + 2),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FixMateFilterChip(
                            label: 'All',
                            selected: _category == null,
                            onTap: () => setState(() => _category = null),
                          ),
                          const SizedBox(width: 8),
                          ...FixMateCategories.initialFour.map(
                            (c) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FixMateFilterChip(
                                label: c.label,
                                selected: _category == c.id,
                                onTap: () => setState(
                                  () => _category =
                                      _category == c.id ? null : c.id,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: FixMateSpacing.sm),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FixMateFilterChip(
                            label: 'Distance',
                            showDropdownChevron: true,
                            selected: _sort == _DiscoverSort.distance,
                            onTap: () =>
                                setState(() => _sort = _DiscoverSort.distance),
                          ),
                          const SizedBox(width: 8),
                          FixMateFilterChip(
                            label: 'Rating',
                            showDropdownChevron: true,
                            selected: _sort == _DiscoverSort.rating,
                            onTap: () =>
                                setState(() => _sort = _DiscoverSort.rating),
                          ),
                          const SizedBox(width: 8),
                          FixMateFilterChip(
                            label: 'Price',
                            showDropdownChevron: true,
                            selected: _sort == _DiscoverSort.price,
                            onTap: () =>
                                setState(() => _sort = _DiscoverSort.price),
                          ),
                          const SizedBox(width: 8),
                          FixMateFilterChip(
                            label: 'Experience',
                            selected: _sort == _DiscoverSort.experience,
                            onTap: () =>
                                setState(() => _sort = _DiscoverSort.experience),
                          ),
                          const SizedBox(width: 8),
                          FixMateFilterChip(
                            label: 'Online Only',
                            selected: _availableOnly,
                            onTap: () => setState(
                              () => _availableOnly = !_availableOnly,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _coverageView
                    ? ListView(
                        padding: const EdgeInsets.all(FixMateSpacing.lg),
                        children: [
                          const FixMateDisclaimerBanner(
                            icon: Icons.map_outlined,
                            title: 'Google Maps Key Required for Live Map',
                            message:
                                'FixMate never displays a fake map. Once Google Maps API keys are supplied, this view renders the live interactive map picker & provider pins. Below are verified service areas.',
                            tone: FixMateBannerTone.info,
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          ...providers.map(
                            (p) => Padding(
                              padding: const EdgeInsets.only(
                                bottom: FixMateSpacing.sm,
                              ),
                              child: FixMateCard(
                                onTap: () =>
                                    context.push('/customer/provider/${p.userId}'),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.location_on_rounded,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            p.displayName,
                                            style: context.textTheme.titleSmall,
                                          ),
                                          Text(
                                            'Covers: ${p.serviceAreas.join(", ")} (up to ${p.serviceRadiusKm.round()} km)',
                                            style: context.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '${p.distanceKm.toStringAsFixed(1)} km',
                                      style: context.textTheme.labelMedium
                                          ?.copyWith(color: colors.primary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : providers.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(FixMateSpacing.lg),
                            child: FixMateEmptyState(
                              icon: Icons.search_off_rounded,
                              title: 'No Matching Providers',
                              message:
                                  'Adjust your search, category, distance, or rating filters to see more results.',
                              actionLabel: 'Reset All',
                              onAction: () {
                                _searchCtrl.clear();
                                setState(() {
                                  _category = null;
                                  _availableOnly = false;
                                  _maxDistanceKm = 20;
                                  _minRating = 0;
                                  _minExperience = 0;
                                });
                              },
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(
                              FixMateSpacing.lg,
                              FixMateSpacing.sm,
                              FixMateSpacing.lg,
                              FixMateSpacing.xxl,
                            ),
                            itemCount: providers.length,
                            itemBuilder: (ctx, i) {
                              final p = providers[i];
                              final u = platform.users
                                  .where((x) => x.id == p.userId)
                                  .firstOrNull;
                              final disc = platform.discounts
                                  .where(
                                    (d) =>
                                        d.providerId == p.userId &&
                                        d.active &&
                                        d.reviewStatus ==
                                            ModerationStatus.approved,
                                  )
                                  .firstOrNull;
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: FixMateSpacing.md,
                                ),
                                child: ProviderProfileCard(
                                  profile: p,
                                  accountUser: u,
                                  activeDiscount: disc,
                                  isFavorite: favIds.contains(p.userId),
                                  onTap: () => context
                                      .push('/customer/provider/${p.userId}'),
                                  onToggleFavorite: () {
                                    if (activeUser == null) return;
                                    store.toggleFavorite(
                                      customerId: activeUser.id,
                                      providerId: p.userId,
                                    );
                                  },
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
