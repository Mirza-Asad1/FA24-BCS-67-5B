import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import 'provider_dashboard_screen.dart';
import 'provider_earnings_screen.dart';
import 'provider_more_screen.dart';
import 'provider_requests_screen.dart';

/// Persistent Provider mobile shell with 5-item watery-glass floating bottom
/// navigation: Home, Requests, Bookings, Earnings, More (PDF §3.2).
class ProviderShellScreen extends ConsumerStatefulWidget {
  const ProviderShellScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<ProviderShellScreen> createState() =>
      _ProviderShellScreenState();
}

class _ProviderShellScreenState extends ConsumerState<ProviderShellScreen> {
  late int _tabIndex;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final userId = platform.activeUserId;
    final pendingCount = platform.bookings
        .where(
          (b) =>
              b.providerId == userId &&
              b.status == BookingStatus.pendingProviderResponse,
        )
        .length;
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
                0 => ProviderDashboardScreen(
                    onJumpTab: (i) => setState(() => _tabIndex = i),
                  ),
                1 => const ProviderRequestsScreen(initialFilter: 0),
                2 => const ProviderRequestsScreen(initialFilter: 1),
                3 => const ProviderEarningsScreen(),
                _ => const ProviderMoreScreen(),
              },
            ),
          ),
          const Positioned(left: 0, right: 0, bottom: 0, child: BottomFade()),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GlassNavigationBar(
              items: GlassNavigationBar.providerItems(
                pendingRequests: pendingCount,
              ),
              currentIndex: _tabIndex,
              onTap: (i) => setState(() => _tabIndex = i),
            ),
          ),
        ],
      ),
    );
  }
}
