import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/config/app_environment.dart';
import 'core/constants/service_categories.dart';
import 'core/theme/fixmate_preferences.dart';
import 'core/theme/fixmate_theme.dart';
import 'data/ai/ai_service_client.dart';
import 'data/auth/account_service.dart';
import 'data/auth/firebase_account_service.dart';
import 'data/firebase/firebase_initializer.dart';
import 'data/notifications/push_service.dart';
import 'data/repositories/fixmate_store.dart';
import 'data/repositories/remote_data_sync.dart';
import 'domain/enums/domain_enums.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/auth/presentation/screens/register_screen.dart';
import 'features/auth/presentation/screens/verification_screen.dart';
import 'features/auth/presentation/screens/welcome_screen.dart';
import 'features/customer/presentation/screens/ai_service_finder_screen.dart';
import 'features/customer/presentation/screens/booking_detail_screen.dart';
import 'features/customer/presentation/screens/booking_request_screen.dart';
import 'features/customer/presentation/screens/customer_notifications_screen.dart';
import 'features/customer/presentation/screens/customer_shell_screen.dart';
import 'features/customer/presentation/screens/discover_providers_screen.dart';
import 'features/customer/presentation/screens/price_approval_screen.dart';
import 'features/customer/presentation/screens/provider_profile_screen.dart';
import 'features/provider/presentation/screens/provider_availability_screen.dart';
import 'features/provider/presentation/screens/provider_booking_detail_screen.dart';
import 'features/provider/presentation/screens/provider_price_proposal_screen.dart';
import 'features/provider/presentation/screens/provider_shell_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final environment = AppEnvironment.fromDartDefines();
  await initializeFixMateFirebase(environment);
  if (environment.backendMode == BackendMode.localDemo) {
    runApp(const ProviderScope(child: FixMateApp()));
    return;
  }

  final container = ProviderContainer(
    overrides: [
      firebaseModeProvider.overrideWithValue(true),
      remoteDataWriterProvider.overrideWith((ref) => FirestoreDataWriter()),
      pushSenderProvider.overrideWith(
        (ref) => HttpPushSender(resolveAiApiBaseUrl()),
      ),
      accountServiceProvider.overrideWith(
        (ref) => FirebaseAccountService(
          ref.watch(fixMateStoreProvider.notifier),
          googleServerClientId: environment.googleServerClientId,
        ),
      ),
    ],
  );
  final accounts =
      container.read(accountServiceProvider) as FirebaseAccountService;
  await accounts.restoreSession();
  runApp(
    UncontrolledProviderScope(container: container, child: const FixMateApp()),
  );
  unawaited(
    listenToPushTaps((data) {
      final route = pushRoute(
        data,
        container.read(fixMateStoreProvider).activeUser,
      );
      if (route == null) return;
      // After the first frame, so that the home screen is below it.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => container.read(mobileRouterProvider).push(route),
      );
    }),
  );
}

final mobileRouterProvider = Provider<GoRouter>((ref) {
  final activeUserId = ref.watch(
    fixMateStoreProvider.select((s) => s.activeUserId),
  );
  final activeUser = ref.watch(
    fixMateStoreProvider.select((s) => s.activeUser),
  );

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final isAuthRoute =
          loc == '/' ||
          loc == '/login' ||
          loc == '/register' ||
          loc == '/verify';

      if (activeUserId == null || activeUser == null) {
        return isAuthRoute ? null : '/';
      }
      if (!activeUser.isFullyVerified) {
        return loc == '/verify' ? null : '/verify';
      }
      if (activeUser.role == UserRole.admin) {
        return '/';
      }
      if (activeUser.role == UserRole.customer && loc.startsWith('/provider')) {
        return '/customer';
      }
      if (activeUser.role == UserRole.provider && loc.startsWith('/customer')) {
        return '/provider';
      }
      if (isAuthRoute) {
        return activeUser.role == UserRole.provider ? '/provider' : '/customer';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/verify', builder: (_, _) => const VerificationScreen()),

      // Customer mobile routes (strictly role-guarded)
      GoRoute(
        path: '/customer',
        builder: (_, _) => const CustomerShellScreen(),
      ),
      GoRoute(
        path: '/customer/discover',
        builder: (_, state) {
          final rawCat = state.uri.queryParameters['category'] ?? '';
          final q = state.uri.queryParameters['q'] ?? '';
          ServiceCategoryId? cat;
          for (final c in ServiceCategoryId.values) {
            if (c.name == rawCat) cat = c;
          }
          return DiscoverProvidersScreen(initialCategory: cat, initialQuery: q);
        },
      ),
      GoRoute(
        path: '/customer/ai-finder',
        builder: (_, _) => const AiServiceFinderScreen(),
      ),
      GoRoute(
        path: '/customer/provider/:id',
        builder: (_, state) =>
            ProviderProfileScreen(providerId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/customer/book/:id',
        builder: (_, state) => BookingRequestScreen(
          providerId: state.pathParameters['id']!,
          rebookDescription: state.uri.queryParameters['desc'],
        ),
      ),
      GoRoute(
        path: '/customer/booking/:id',
        builder: (_, state) =>
            BookingDetailScreen(bookingId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/customer/price-approval/:id',
        builder: (_, state) =>
            PriceApprovalScreen(bookingId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/customer/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),

      // Provider mobile routes (strictly role-guarded)
      GoRoute(
        path: '/provider',
        builder: (_, _) => const ProviderShellScreen(),
      ),
      GoRoute(
        path: '/provider/booking/:id',
        builder: (_, state) =>
            ProviderBookingDetailScreen(bookingId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/provider/price-proposal/:id',
        builder: (_, state) =>
            ProviderPriceProposalScreen(bookingId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/provider/availability',
        builder: (_, _) => const ProviderAvailabilityScreen(),
      ),
      GoRoute(
        path: '/provider/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
    ],
  );
});

final _messengerKey = GlobalKey<ScaffoldMessengerState>();

class FixMateApp extends ConsumerWidget {
  const FixMateApp({super.key, this.useGoogleFonts = true});

  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(accessibilityVisualPrefsProvider);
    final router = ref.watch(mobileRouterProvider);
    ref.listen(remoteSaveErrorProvider, (_, message) {
      if (message == null) return;
      _messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(message)),
      );
      ref.read(remoteSaveErrorProvider.notifier).clear();
    });

    return MaterialApp.router(
      scaffoldMessengerKey: _messengerKey,
      title: 'FixMate',
      debugShowCheckedModeBanner: false,
      theme: FixMateTheme.dark(
        useSolidGlassFallback: prefs.solidGlassFallback,
        reducedMotion: prefs.reducedMotion,
        useGoogleFonts: useGoogleFonts,
      ),
      // White status bar icons over the dark background.
      builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: child ?? const SizedBox.shrink(),
      ),
      routerConfig: router,
    );
  }
}
