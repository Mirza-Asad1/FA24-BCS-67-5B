import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/fixmate_preferences.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/utils/pk_phone.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/location/location_service.dart';
import '../../../../data/auth/account_service.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/ui_helpers.dart';
import '../../../../shared/current_location_button.dart';
import '../widgets/provider_profile_card.dart';
import 'customer_bookings_screen.dart';
import 'customer_home_screen.dart';

/// Persistent Customer mobile shell with a floating glass navigation: Home,
/// Bookings, Favorites and Profile tabs, plus a button for the AI Finder.
class CustomerShellScreen extends ConsumerStatefulWidget {
  const CustomerShellScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<CustomerShellScreen> createState() =>
      _CustomerShellScreenState();
}

class _CustomerShellScreenState extends ConsumerState<CustomerShellScreen> {
  late int _tabIndex;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final duration = FixMateMotion.resolve(
      context,
      FixMateMotion.normal,
      forceReduced: context.fmGlass.reducedMotion,
    );

    return Scaffold(
      backgroundColor: context.fmColors.background,
      body: Stack(
        children: [
          AnimatedSwitcher(
            duration: duration,
            child: KeyedSubtree(
              key: ValueKey<int>(_tabIndex),
              child: switch (_tabIndex) {
                0 => const CustomerHomeScreen(),
                1 => const CustomerBookingsScreen(),
                2 => _CustomerFavoritesView(
                    onExplore: () => setState(() => _tabIndex = 0),
                  ),
                _ => const _CustomerProfileView(),
              },
            ),
          ),
          const Positioned(left: 0, right: 0, bottom: 0, child: BottomFade()),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GlassNavigationBar(
              items: GlassNavigationBar.customerItems,
              // The AI Finder button sits between the tabs but is not one.
              currentIndex: _tabIndex < GlassNavigationBar.aiFinderIndex
                  ? _tabIndex
                  : _tabIndex + 1,
              onTap: (i) {
                if (i == GlassNavigationBar.aiFinderIndex) {
                  context.push('/customer/ai-finder');
                  return;
                }
                setState(
                  () => _tabIndex =
                      i < GlassNavigationBar.aiFinderIndex ? i : i - 1,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerFavoritesView extends ConsumerWidget {
  const _CustomerFavoritesView({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final user = platform.activeUser;
    final favIds =
        Set<String>.from(platform.favoriteMap[user?.id ?? ''] ?? const []);
    final favProviders = platform.providerProfiles
        .where((p) => favIds.contains(p.userId))
        .toList();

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
                'Favorites',
                style: context.textTheme.headlineMedium?.copyWith(
                  color: context.fmColors.secondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Saved professionals for quicker booking & rebooking.',
                style: context.textTheme.bodySmall,
              ),
              const SizedBox(height: FixMateSpacing.lg),
              if (favProviders.isEmpty)
                FixMateEmptyState(
                  icon: Icons.favorite_border_rounded,
                  title: 'No Saved Professionals',
                  message:
                      'Tap the heart icon on any provider card to bookmark them here.',
                  actionLabel: 'Browse Home',
                  onAction: onExplore,
                )
              else
                ...favProviders.map((p) {
                  final pu = platform.users
                      .where((u) => u.id == p.userId)
                      .firstOrNull;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: FixMateSpacing.md),
                    child: ProviderProfileCard(
                      profile: p,
                      accountUser: pu,
                      isFavorite: true,
                      onTap: () =>
                          context.push('/customer/provider/${p.userId}'),
                      onToggleFavorite: () {
                        if (user == null) return;
                        store.toggleFavorite(
                          customerId: user.id,
                          providerId: p.userId,
                        );
                      },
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

class _CustomerProfileView extends ConsumerWidget {
  const _CustomerProfileView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final prefs = ref.watch(accessibilityVisualPrefsProvider);
    final prefsNotifier = ref.read(accessibilityVisualPrefsProvider.notifier);
    final user = platform.activeUser;
    final colors = context.fmColors;

    if (user == null) return const SizedBox.shrink();
    final myAddresses =
        platform.addresses.where((a) => a.ownerId == user.id).toList();
    final myDisputes =
        platform.disputes.where((d) => d.reporterId == user.id).toList();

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
                'Profile & Settings',
                style: context.textTheme.headlineMedium?.copyWith(
                  color: colors.secondary,
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateHeroCard(
                padding: const EdgeInsets.all(FixMateSpacing.lg),
                child: Row(
                  children: [
                    FixMateAvatar(
                      initials: user.initials,
                      size: 56,
                    ),
                    const SizedBox(width: FixMateSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.fullName,
                            style: context.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            user.email,
                            style: context.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            children: [
                              FixMateStatusBadge(
                                label: user.accountStatus.label,
                                tone: FixMateBadgeTone.gold,
                                compact: true,
                              ),
                              if (user.warningCount > 0)
                                FixMateStatusBadge(
                                  label: '${user.warningCount} Warning(s)',
                                  tone: FixMateBadgeTone.error,
                                  compact: true,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit Profile',
                      onPressed: () => _openEditProfile(context, ref, user.id),
                      icon: const Icon(Icons.edit_outlined, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Saved Addresses (${myAddresses.length})',
                            style: context.textTheme.titleSmall,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              _openAddAddress(context, ref, user.id, user.city),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add'),
                        ),
                      ],
                    ),
                    if (myAddresses.isEmpty)
                      Text('No saved addresses yet.', style: context.textTheme.bodySmall)
                    else
                      ...myAddresses.map(
                        (a) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: Icon(
                            Icons.location_on_outlined,
                            color: colors.primary,
                          ),
                          title: Text(a.label),
                          subtitle: Text(a.formattedAddress),
                          trailing: IconButton(
                            icon: Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: colors.textMuted,
                            ),
                            onPressed: () => store.deleteSavedAddress(a.id),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (myDisputes.isNotEmpty) ...[
                const SizedBox(height: FixMateSpacing.md),
                FixMateCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('My Complaints & Disputes', style: context.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      ...myDisputes.map(
                        (d) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '#${d.bookingCode}: ${d.category.label}',
                                  style: context.textTheme.bodySmall,
                                ),
                              ),
                              FixMateStatusBadge(
                                label: d.status.label,
                                tone: disputeTone(d.status),
                                compact: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reduced Motion / Solid Glass'),
                  subtitle: const Text(
                    'Maximum legibility & lower GPU load on older devices',
                  ),
                  value: prefs.solidGlassFallback,
                  onChanged: (_) => prefsNotifier.toggleGlassPerformanceMode(),
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.notifications_none_rounded, color: colors.primary),
                      title: const Text('Notifications'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/customer/notifications'),
                    ),
                    const Divider(),
                    if (!ref.watch(firebaseModeProvider)) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.swap_horiz_rounded, color: colors.accentDark),
                      title: const Text('Switch to Provider Demo'),
                      subtitle: const Text('Preview Ali Electrician (Demo Mode)'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        store.signInAsDemoRole(UserRole.provider);
                        context.go('/provider');
                      },
                    ),
                    const Divider(),
                    ],
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.logout_rounded, color: colors.error),
                      title: Text(
                        'Sign Out',
                        style: TextStyle(color: colors.error),
                      ),
                      onTap: () async {
                        await ref.read(accountServiceProvider).signOut();
                        if (context.mounted) context.go('/');
                      },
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

  void _openEditProfile(BuildContext context, WidgetRef ref, String userId) {
    final user = ref
        .read(fixMateStoreProvider)
        .users
        .firstWhere((u) => u.id == userId);
    final nameCtrl = TextEditingController(text: user.fullName);
    final phoneCtrl = TextEditingController(text: localPhone(user.phone));
    final cityCtrl = TextEditingController(text: user.city);
    final addrCtrl = TextEditingController(text: user.address);

    showFixMateGlassSheet<void>(
      context: context,
      title: 'Edit Customer Profile',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FixMateTextField(label: 'Full Name', controller: nameCtrl),
          const SizedBox(height: 10),
          FixMateTextField(
            label: 'Mobile Number',
            controller: phoneCtrl,
            keyboardType: TextInputType.phone,
            inputFormatters: const [PkPhoneFormatter()],
          ),
          const SizedBox(height: 10),
          FixMateTextField(label: 'City', controller: cityCtrl),
          const SizedBox(height: 10),
          FixMateTextField(label: 'Default Address', controller: addrCtrl),
          const SizedBox(height: 16),
          FixMateButton(
            label: 'Save Changes',
            expanded: true,
            onPressed: () {
              final res = ref.read(fixMateStoreProvider.notifier).updateCustomerProfile(
                    userId: userId,
                    fullName: nameCtrl.text,
                    phone: phoneCtrl.text,
                    city: cityCtrl.text,
                    address: addrCtrl.text,
                  );
              Navigator.of(ctx).pop();
              showFixMateSnack(
                context,
                res.failure?.message ?? 'Profile updated.',
              );
            },
          ),
        ],
      ),
    );
  }

  void _openAddAddress(
    BuildContext context,
    WidgetRef ref,
    String ownerId,
    String defaultCity,
  ) {
    final labelCtrl = TextEditingController();
    final areaCtrl = TextEditingController();
    final cityCtrl = TextEditingController(text: defaultCity);
    final streetCtrl = TextEditingController();
    CurrentPlace? found;

    showFixMateGlassSheet<void>(
      context: context,
      title: 'Add Service Address',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CurrentLocationButton(
            onFound: (place) {
              found = place;
              areaCtrl.text = place.area;
              if (place.city.isNotEmpty) cityCtrl.text = place.city;
              streetCtrl.text = place.address;
            },
          ),
          const SizedBox(height: 10),
          FixMateTextField(label: 'Label', hintText: 'Home / Office', controller: labelCtrl),
          const SizedBox(height: 10),
          FixMateTextField(label: 'Area', hintText: 'Johar Town', controller: areaCtrl),
          const SizedBox(height: 10),
          FixMateTextField(label: 'City', controller: cityCtrl),
          const SizedBox(height: 10),
          FixMateTextField(
            label: 'Complete Address',
            hintText: 'House, Street, Sector',
            controller: streetCtrl,
          ),
          const SizedBox(height: 16),
          FixMateButton(
            label: 'Save Address',
            expanded: true,
            onPressed: () {
              final res = ref.read(fixMateStoreProvider.notifier).addSavedAddress(
                    ownerId: ownerId,
                    label: labelCtrl.text,
                    area: areaCtrl.text,
                    city: cityCtrl.text,
                    formattedAddress: streetCtrl.text,
                    latitude: found?.latitude,
                    longitude: found?.longitude,
                  );
              if (res.isOk) {
                Navigator.of(ctx).pop();
                showFixMateSnack(context, 'Saved address added.');
              } else {
                showFixMateSnack(ctx, res.failure!.message, isError: true);
              }
            },
          ),
        ],
      ),
    );
  }
}
