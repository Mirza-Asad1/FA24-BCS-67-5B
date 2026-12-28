import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/service_categories.dart';
import '../../core/errors/app_failure.dart';
import '../../core/utils/pk_phone.dart';
import '../../domain/entities/entities.dart';
import '../../domain/enums/domain_enums.dart';
import '../../domain/services/business_rules.dart';
import '../demo/demo_seed_data.dart';
import '../notifications/push_service.dart';
import '../payments/payment_gateway_adapter.dart';
import 'account_builder.dart';
import 'admin_sync.dart';
import 'booking_sync.dart';
import 'remote_data_sync.dart';

const String _storageKey = 'fixmate_platform_state_v1';
const _uuid = Uuid();

final paymentGatewayAdapterProvider = Provider<PaymentGatewayAdapter>(
  (ref) => const UnconfiguredPaymentGatewayAdapter(),
);

/// True when accounts come from Firebase. Overridden in `main` for Firebase
/// mode; the default keeps the app in local demo mode.
final firebaseModeProvider = Provider<bool>((ref) => false);

final fixMateStoreProvider =
    NotifierProvider<FixMateStoreNotifier, PlatformState>(
  FixMateStoreNotifier.new,
);

/// Centralized authoritative local marketplace store (Demo Mode) persisted to
/// `shared_preferences`. In Firebase mode, replace this notifier's persistence
/// hooks with Firestore + Cloud Functions repositories (see `firebase/`).
class FixMateStoreNotifier extends Notifier<PlatformState> {
  bool _firebaseMode = false;

  /// True once live booking data arrives. It then undoes refused steps itself.
  bool _liveBookings = false;
  List<BusySlot> _busySlots = const [];
  Map<String, String> _contacts = const {};
  Future<bool> _lastSave = Future.value(true);

  /// Whether the latest change reached the server. Stays pending while offline.
  Future<bool> get lastSave => _lastSave;

  /// Longer IDs online, where all users share one database.
  String _newId(String prefix, [int demoLength = 8]) {
    final id = _uuid.v4();
    return '$prefix-${_firebaseMode ? id : id.substring(0, demoLength)}';
  }

  DateTime _now() => DateTime.now();

  String? get activeUserId => state.activeUserId;

  AppUser? get activeUser => state.activeUser;

  /// Categories and policy only: no demo people, bookings or passwords.
  static PlatformState _emptyRemoteState() {
    final seed = DemoSeedData.createInitialState();
    return PlatformState(
      users: const [],
      providerProfiles: const [],
      categories: seed.categories,
      addresses: const [],
      availabilityRules: const [],
      portfolioItems: const [],
      discounts: const [],
      bookings: const [],
      bookingEvents: const [],
      priceProposals: const [],
      payments: const [],
      receipts: const [],
      reviews: const [],
      favoriteMap: const {},
      disputes: const [],
      noShowReports: const [],
      notifications: const [],
      auditLogs: const [],
      policy: seed.policy,
    );
  }

  @override
  PlatformState build() {
    // Firebase mode never loads or overwrites the device's demo data.
    _firebaseMode = ref.watch(firebaseModeProvider);
    if (_firebaseMode) return _emptyRemoteState();

    // Load persisted demo state asynchronously after seeding defaults synchronously.
    _hydrateFromDisk();
    return DemoSeedData.createInitialState();
  }

  Future<void> _hydrateFromDisk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      state = PlatformState.fromJson(decoded);
      sweepExpiredBookings();
    } catch (err) {
      debugPrint('FixMateStore hydration skipped: $err');
    }
  }

  Future<void> _persist() async {
    if (_firebaseMode) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(state.toJson()));
    } catch (err) {
      debugPrint('FixMateStore persist warning: $err');
    }
  }

  void _commit(PlatformState next) {
    final previous = state;
    state = next;
    if (_firebaseMode) {
      _lastSave = _saveRemotely(previous, next);
    } else {
      _persist();
    }
  }

  /// Sends the user's own edits to the server, and undoes them on the device
  /// when the server refuses, so the app never shows unsaved data as saved.
  Future<bool> _saveRemotely(PlatformState before, PlatformState after) async {
    final writer = ref.read(remoteDataWriterProvider);
    final uid = after.activeUserId;
    final changes = after.activeUser?.role == UserRole.admin
        ? adminDataChanges(before, after)
        : [
            ...ownDataChanges(before, after),
            ...bookingDataChanges(before, after),
          ];
    if (writer == null || uid == null || changes.isEmpty) return true;
    try {
      await writer.save(changes);
      if (!ref.mounted) return true;
      final notices = [
        for (final c in changes)
          if (c.collection == 'notifications' && !c.merge) c.id,
      ];
      if (notices.isNotEmpty) {
        unawaited(ref.read(pushSenderProvider)?.send(notices));
      }
      return true;
    } catch (err) {
      debugPrint('Changes were not saved: ${err.runtimeType}');
      if (!ref.mounted || state.activeUserId != uid) return false;
      final old = before.activeUser;
      state = state.copyWith(
        users: [
          for (final u in state.users) u.id == uid && old != null ? old : u,
        ],
        providerProfiles: [
          ...before.providerProfiles.where((p) => p.userId == uid),
          ...state.providerProfiles.where((p) => p.userId != uid),
        ],
        availabilityRules: [
          ...before.availabilityRules.where((r) => r.providerId == uid),
          ...state.availabilityRules.where((r) => r.providerId != uid),
        ],
        addresses: before.addresses,
        favoriteMap: before.favoriteMap,
        bookings: _liveBookings ? null : before.bookings,
        bookingEvents: _liveBookings ? null : before.bookingEvents,
        priceProposals: _liveBookings ? null : before.priceProposals,
        payments: _liveBookings ? null : before.payments,
        receipts: _liveBookings ? null : before.receipts,
        reviews: _liveBookings ? null : before.reviews,
        notifications: _liveBookings ? null : before.notifications,
        disputes: _liveBookings ? null : before.disputes,
        noShowReports: _liveBookings ? null : before.noShowReports,
      );
      ref
          .read(remoteSaveErrorProvider.notifier)
          .report('Your change could not be saved. Please try again.');
      return false;
    }
  }

  Future<void> resetDemoData() async {
    if (_firebaseMode) return;
    final fresh = DemoSeedData.createInitialState();
    _commit(fresh);
  }

  // ---------------------------------------------------------------------------
  // AUTHENTICATION & ONBOARDING (Brief §3)
  // ---------------------------------------------------------------------------

  ActionResult<AppUser> signIn({
    required String email,
    required String password,
    UserRole? requiredRole,
  }) {
    final normalized = email.trim().toLowerCase();
    final user = state.users
        .where((u) => u.email.toLowerCase() == normalized)
        .firstOrNull;
    if (user == null) {
      return ActionResult.err(
        FailureCode.notFound,
        'No account found for $normalized.',
      );
    }
    final expected = state.demoPasswordMap[normalized];
    if (expected == null || expected != password) {
      return ActionResult.err(
        FailureCode.unauthorized,
        'Incorrect password. Please try again.',
      );
    }
    if (requiredRole != null && user.role != requiredRole) {
      return ActionResult.err(
        FailureCode.forbidden,
        'This sign-in portal is restricted to ${requiredRole.label} accounts.',
      );
    }
    if (user.accountStatus == AccountStatus.rejected) {
      return ActionResult.err(
        FailureCode.forbidden,
        'This account has been rejected by platform moderation.',
      );
    }
    _commit(state.copyWith(activeUserId: user.id));
    sweepExpiredBookings();
    return ActionResult.ok(user);
  }

  /// Loads the signed-in Firebase account's own records into the app state.
  void applyRemoteAccount(
    NewAccount account, {
    List<ServiceAddressEntity>? addresses,
    List<String> favorites = const [],
  }) {
    if (!_firebaseMode) {
      throw StateError('Remote accounts are only available in Firebase mode.');
    }
    _clearRemoteBookings();
    state = _emptyRemoteState().copyWith(
      users: [account.user],
      addresses: addresses ?? [?account.address],
      providerProfiles: [?account.providerProfile],
      availabilityRules: [?account.availability],
      favoriteMap: {account.user.id: favorites},
      activeUserId: account.user.id,
    );
  }

  /// Replaces the bookable providers. The signed-in provider's own records
  /// are kept, because this device already has their latest edits.
  void applyRemoteProviders(
    List<ProviderProfile> profiles,
    List<AvailabilityRules> rules,
  ) {
    final uid = state.activeUserId;
    if (!_firebaseMode || uid == null) return;
    final others = profiles.where((p) => p.userId != uid).toList();
    final own = profiles.where((p) => p.userId == uid).firstOrNull;
    state = state.copyWith(
      providerProfiles: [
        for (final p in state.providerProfiles)
          if (p.userId == uid)
            // Ratings and job counts are changed by others, so follow them.
            p.copyWith(
              ratingAggregate: own?.ratingAggregate,
              reviewCount: own?.reviewCount,
              completedJobsCount: own?.completedJobsCount,
            ),
        ...others,
      ],
      availabilityRules: [
        ...state.availabilityRules.where((r) => r.providerId == uid),
        ...rules.where((r) => r.providerId != uid),
      ],
    );
    _rebuildPeople();
  }

  /// Replaces the given lists with the server's copy, newest first.
  void applyRemoteBookingData({
    List<Booking>? bookings,
    List<BookingEvent>? events,
    List<PriceProposal>? proposals,
    List<PaymentRecord>? payments,
    List<ReceiptRecord>? receipts,
    List<ReviewRecord>? reviews,
    List<AppNotification>? notifications,
    List<ComplaintDispute>? disputes,
    List<NoShowReport>? noShowReports,
  }) {
    if (!_firebaseMode || state.activeUserId == null) return;
    _liveBookings = true;
    List<T>? newestFirst<T>(List<T>? list, DateTime Function(T) dateOf) =>
        list == null
            ? null
            : ([...list]..sort((a, b) => dateOf(b).compareTo(dateOf(a))));
    state = state.copyWith(
      bookings: newestFirst(bookings, (b) => b.createdAt),
      bookingEvents: newestFirst(events, (e) => e.createdAt),
      priceProposals: newestFirst(proposals, (p) => p.proposedAt),
      payments: newestFirst(payments, (p) => p.createdAt),
      receipts: newestFirst(receipts, (r) => r.issuedAt),
      reviews: newestFirst(reviews, (r) => r.createdAt),
      notifications: newestFirst(notifications, (n) => n.createdAt),
      disputes: newestFirst(disputes, (d) => d.createdAt),
      noShowReports: newestFirst(noShowReports, (r) => r.createdAt),
    );
    if (bookings != null) {
      sweepExpiredBookings();
      _rebuildPeople();
    }
  }

  /// Replaces the given lists of the Admin console with the server's copy.
  void applyAdminData({
    List<AppUser>? users,
    List<ProviderProfile>? profiles,
    List<AdminAuditLog>? logs,
  }) {
    final admin = state.activeUser;
    if (!_firebaseMode || admin?.role != UserRole.admin) return;
    state = state.copyWith(
      users: users == null
          ? null
          : [admin!, ...users.where((u) => u.id != admin.id)],
      providerProfiles: profiles,
      auditLogs: logs,
    );
  }

  /// Settings that admins can change for everyone.
  void applyPlatformSettings({
    ConfigurablePolicy? policy,
    List<ServiceCategoryEntity>? categories,
  }) {
    if (!_firebaseMode || state.activeUserId == null) return;
    final saved = {for (final c in categories ?? const []) c.id: c};
    state = state.copyWith(
      policy: policy,
      categories: [for (final c in state.categories) saved[c.id] ?? c],
    );
  }

  void applyRemoteBusySlots(List<BusySlot> slots) {
    if (_firebaseMode && state.activeUserId != null) _busySlots = slots;
  }

  /// Phone numbers of people this user has a booking with, by user ID.
  void applyRemoteContacts(Map<String, String> phones) {
    if (!_firebaseMode || state.activeUserId == null) return;
    _contacts = {..._contacts, ...phones};
    _rebuildPeople();
  }

  void _clearRemoteBookings() {
    _liveBookings = false;
    _busySlots = const [];
    _contacts = const {};
  }

  /// The signed-in user, listed providers, and the other party of each booking.
  void _rebuildPeople() {
    // Admins receive the full user list instead.
    if (state.activeUser?.role == UserRole.admin) return;
    final uid = state.activeUserId;
    final people = <String, AppUser>{};
    for (final b in state.bookings) {
      final isCustomer = b.customerId == uid;
      final id = isCustomer ? b.providerId : b.customerId;
      people[id] ??= _publicUser(
        id: id,
        role: isCustomer ? UserRole.provider : UserRole.customer,
        name: isCustomer ? b.providerName : b.customerName,
      );
    }
    for (final p in state.providerProfiles) {
      people[p.userId] = _publicUser(
        id: p.userId,
        role: UserRole.provider,
        name: p.displayName,
        city: p.city,
        initials: p.initials,
      );
    }
    people.remove(uid);
    state = state.copyWith(
      users: [...state.users.where((u) => u.id == uid), ...people.values],
    );
  }

  /// Contact details are private, so they stay empty until a booking unlocks
  /// the phone number. The security rules only list active, verified providers.
  AppUser _publicUser({
    required String id,
    required UserRole role,
    required String name,
    String city = '',
    String? initials,
  }) =>
      AppUser(
        id: id,
        role: role,
        fullName: name,
        email: '',
        phone: _contacts[id] ?? '',
        emailVerified: true,
        phoneVerified: true,
        accountStatus: AccountStatus.active,
        city: city,
        address: '',
        initials: initials ?? AccountBuilder.initialsOf(name),
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );

  /// Replaces the signed-in user after a verified change on the server.
  void applyRemoteUser(AppUser user) {
    if (!_firebaseMode || state.activeUserId != user.id) return;
    // A new object would restart the navigation, so skip identical data.
    if (jsonEncode(activeUser?.toJson()) == jsonEncode(user.toJson())) return;
    state = state.copyWith(
      users: [
        for (final u in state.users) u.id == user.id ? user : u,
      ],
    );
  }

  void signInAsDemoRole(UserRole role) {
    if (_firebaseMode) return;
    final targetId = switch (role) {
      UserRole.customer => DemoSeedData.demoCustomerId,
      UserRole.provider => DemoSeedData.demoProviderAliId,
      UserRole.admin => DemoSeedData.demoAdminId,
    };
    _commit(state.copyWith(activeUserId: targetId));
    sweepExpiredBookings();
  }

  void signOut() {
    if (_firebaseMode) {
      _clearRemoteBookings();
      state = _emptyRemoteState();
      return;
    }
    _commit(state.copyWith(clearActiveUser: true));
  }

  ActionResult<AppUser> registerCustomer({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String city,
    required String address,
  }) {
    final invalid = _validateRegistration(
      fullName: fullName,
      email: email,
      password: password,
      phone: phone,
    );
    if (invalid != null) return invalid;
    final account = AccountBuilder.customer(
      id: 'cust-${_uuid.v4().substring(0, 8)}',
      addressId: 'addr-${_uuid.v4().substring(0, 8)}',
      fullName: fullName,
      email: email,
      phone: phone,
      city: city,
      address: address,
      now: _now(),
    );
    return _commitNewAccount(account, password);
  }

  ActionResult<AppUser> registerProvider({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String city,
    required String address,
    required ServiceCategoryId categoryId,
    required List<String> skills,
    required int experienceYears,
    required String description,
    required int startingChargePkr,
    required int visitFeePkr,
  }) {
    final invalid = _validateRegistration(
      fullName: fullName,
      email: email,
      password: password,
      phone: phone,
      startingChargePkr: startingChargePkr,
      visitFeePkr: visitFeePkr,
    );
    if (invalid != null) return invalid;
    final account = AccountBuilder.provider(
      id: 'prov-${_uuid.v4().substring(0, 8)}',
      fullName: fullName,
      email: email,
      phone: phone,
      city: city,
      address: address,
      categoryId: categoryId,
      skills: skills,
      experienceYears: experienceYears,
      description: description,
      startingChargePkr: startingChargePkr,
      visitFeePkr: visitFeePkr,
      policy: state.policy,
      now: _now(),
    );
    return _commitNewAccount(account, password);
  }

  ActionResult<AppUser>? _validateRegistration({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    int? startingChargePkr,
    int? visitFeePkr,
  }) {
    final message = AccountBuilder.validate(
      fullName: fullName,
      email: email,
      password: password,
      phone: phone,
      startingChargePkr: startingChargePkr,
      visitFeePkr: visitFeePkr,
    );
    if (message != null) {
      return ActionResult.err(FailureCode.validation, message);
    }
    final normalized = AccountBuilder.normalizeEmail(email);
    if (state.users.any((u) => u.email.toLowerCase() == normalized)) {
      return ActionResult.err(
        FailureCode.conflict,
        'An account with this email already exists.',
      );
    }
    if (_phoneTaken(phone)) return ActionResult.err(FailureCode.conflict, phoneTaken);
    return null;
  }

  /// Online, other people's numbers are unknown here and the server checks.
  bool _phoneTaken(String phone, {String? exceptUserId}) {
    final number = toE164Phone(phone);
    return state.users.any(
      (u) => u.id != exceptUserId && toE164Phone(u.phone) == number,
    );
  }

  ActionResult<AppUser> _commitNewAccount(NewAccount account, String password) {
    final user = account.user;
    _commit(
      state.copyWith(
        users: [...state.users, user],
        addresses: [...state.addresses, ?account.address],
        providerProfiles: [...state.providerProfiles, ?account.providerProfile],
        availabilityRules: [...state.availabilityRules, ?account.availability],
        demoPasswordMap: {...state.demoPasswordMap, user.email: password},
        activeUserId: user.id,
      ),
    );
    return ActionResult.ok(user);
  }

  /// Marks the email verified, which activates a new account. Phone numbers
  /// are only checked for their form (Brief §3 — CNIC/certificates are not
  /// onboarding requirements).
  ActionResult<AppUser> completeVerification({
    required String userId,
  }) {
    final idx = state.users.indexWhere((u) => u.id == userId);
    if (idx < 0) {
      return ActionResult.err(FailureCode.notFound, 'User not found.');
    }
    final current = state.users[idx];
    final shouldActivate =
        current.accountStatus == AccountStatus.pendingVerification;
    final updated = current.copyWith(
      emailVerified: true,
      accountStatus:
          shouldActivate ? AccountStatus.active : current.accountStatus,
      updatedAt: _now(),
    );
    final users = [...state.users]..[idx] = updated;
    _commit(state.copyWith(users: users));
    return ActionResult.ok(updated);
  }

  ActionResult<void> updateCustomerProfile({
    required String userId,
    required String fullName,
    required String phone,
    required String city,
    required String address,
  }) {
    final idx = state.users.indexWhere((u) => u.id == userId);
    if (idx < 0) {
      return ActionResult.err(FailureCode.notFound, 'Account not found.');
    }
    final oldPhone = state.users[idx].phone;
    final phoneChanged = localPhone(phone) != localPhone(oldPhone);
    if (phoneChanged) {
      final problem = phoneProblem(phone);
      if (problem != null) {
        return ActionResult.err(FailureCode.validation, problem);
      }
      if (_phoneTaken(phone, exceptUserId: userId)) {
        return ActionResult.err(FailureCode.conflict, phoneTaken);
      }
    }
    final updated = state.users[idx].copyWith(
      fullName: fullName.trim(),
      phone: phoneChanged ? toE164Phone(phone) : oldPhone,
      city: city.trim(),
      address: address.trim(),
      initials: AccountBuilder.initialsOf(fullName),
      updatedAt: _now(),
    );
    final users = [...state.users]..[idx] = updated;
    _commit(state.copyWith(users: users));
    return ActionResult.ok(null);
  }

  ActionResult<void> updateProviderProfile({
    required String providerId,
    required String displayName,
    required String description,
    required List<String> skills,
    required int experienceYears,
    required int startingChargePkr,
    required int visitFeePkr,
    required String additionalWorkNote,
    required int maxAdvanceBookingDays,
  }) {
    final idx = state.providerProfiles.indexWhere((p) => p.userId == providerId);
    if (idx < 0) {
      return ActionResult.err(FailureCode.notFound, 'Provider not found.');
    }
    final cappedMax =
        maxAdvanceBookingDays.clamp(1, state.policy.maxAdvanceBookingDays);
    final updated = state.providerProfiles[idx].copyWith(
      displayName: displayName.trim(),
      description: description.trim(),
      skills: skills,
      experienceYears: experienceYears,
      startingChargePkr: startingChargePkr,
      visitFeePkr: visitFeePkr,
      additionalWorkNote: additionalWorkNote.trim(),
      maxAdvanceBookingDays: cappedMax,
    );
    final list = [...state.providerProfiles]..[idx] = updated;
    _commit(state.copyWith(providerProfiles: list));
    return ActionResult.ok(null);
  }

  // ---------------------------------------------------------------------------
  // ADDRESSES & FAVORITES
  // ---------------------------------------------------------------------------

  ActionResult<ServiceAddressEntity> addSavedAddress({
    required String ownerId,
    required String label,
    required String area,
    required String city,
    required String formattedAddress,
    double? latitude,
    double? longitude,
    bool makeDefault = false,
  }) {
    if (area.trim().isEmpty || formattedAddress.trim().length < 5) {
      return ActionResult.err(
        FailureCode.validation,
        'Enter area and complete street address.',
      );
    }
    final addr = ServiceAddressEntity(
      id: 'addr-${_uuid.v4().substring(0, 8)}',
      ownerId: ownerId,
      label: label.trim().isEmpty ? 'Saved Address' : label.trim(),
      area: area.trim(),
      city: city.trim(),
      formattedAddress: formattedAddress.trim(),
      latitude: latitude,
      longitude: longitude,
      isDefault: makeDefault,
    );
    final nextList = state.addresses.map((a) {
      if (makeDefault && a.ownerId == ownerId) {
        return a.copyWith(isDefault: false);
      }
      return a;
    }).toList()
      ..insert(0, addr);
    _commit(state.copyWith(addresses: nextList));
    return ActionResult.ok(addr);
  }

  void deleteSavedAddress(String addressId) {
    _commit(
      state.copyWith(
        addresses: state.addresses.where((a) => a.id != addressId).toList(),
      ),
    );
  }

  void toggleFavorite({required String customerId, required String providerId}) {
    final current = List<String>.from(state.favoriteMap[customerId] ?? const []);
    if (current.contains(providerId)) {
      current.remove(providerId);
    } else {
      current.add(providerId);
    }
    _commit(
      state.copyWith(
        favoriteMap: {...state.favoriteMap, customerId: current},
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PROVIDER ONLINE, AVAILABILITY, SERVICE AREAS, PORTFOLIO, DISCOUNTS
  // ---------------------------------------------------------------------------

  void toggleProviderOnline(String providerId, bool isOnline) {
    final idx = state.providerProfiles.indexWhere((p) => p.userId == providerId);
    if (idx < 0) return;
    final list = [...state.providerProfiles]
      ..[idx] = state.providerProfiles[idx].copyWith(isOnline: isOnline);
    _commit(state.copyWith(providerProfiles: list));
  }

  void updateAvailabilityRules(AvailabilityRules rules) {
    final idx =
        state.availabilityRules.indexWhere((r) => r.providerId == rules.providerId);
    final list = [...state.availabilityRules];
    if (idx >= 0) {
      list[idx] = rules;
    } else {
      list.add(rules);
    }
    _commit(state.copyWith(availabilityRules: list));
  }

  void updateServiceAreas({
    required String providerId,
    required List<String> serviceAreas,
    required double radiusKm,
    required int travelChargePerKmPkr,
    required int maxAdvanceBookingDays,
  }) {
    final idx = state.providerProfiles.indexWhere((p) => p.userId == providerId);
    if (idx < 0) return;
    final capped =
        maxAdvanceBookingDays.clamp(1, state.policy.maxAdvanceBookingDays);
    final list = [...state.providerProfiles]
      ..[idx] = state.providerProfiles[idx].copyWith(
        serviceAreas: serviceAreas,
        serviceRadiusKm: radiusKm,
        travelChargePerKmPkr: travelChargePerKmPkr,
        maxAdvanceBookingDays: capped,
      );
    _commit(state.copyWith(providerProfiles: list));
  }

  ActionResult<PortfolioItem> addPortfolioItem({
    required String providerId,
    required String title,
    required String caption,
    required String themeKey,
  }) {
    if (_firebaseMode) {
      return ActionResult.err(
        FailureCode.unconfiguredIntegration,
        'Portfolio items cannot be saved online yet.',
      );
    }
    if (title.trim().length < 3) {
      return ActionResult.err(FailureCode.validation, 'Enter a short work title.');
    }
    final item = PortfolioItem(
      id: 'pf-${_uuid.v4().substring(0, 8)}',
      providerId: providerId,
      title: title.trim(),
      caption: caption.trim(),
      themeKey: themeKey,
      moderationStatus: ModerationStatus.pendingReview,
      createdAt: _now(),
    );
    _commit(state.copyWith(portfolioItems: [item, ...state.portfolioItems]));
    return ActionResult.ok(item);
  }

  void removePortfolioItem({required String providerId, required String itemId}) {
    _commit(
      state.copyWith(
        portfolioItems: state.portfolioItems
            .where((i) => !(i.id == itemId && i.providerId == providerId))
            .toList(),
      ),
    );
  }

  ActionResult<DiscountOffer> createDiscount({
    required String providerId,
    required ServiceCategoryId categoryId,
    required String title,
    required DiscountType type,
    required int value,
    required DateTime startAt,
    required DateTime endAt,
  }) {
    if (_firebaseMode) {
      return ActionResult.err(
        FailureCode.unconfiguredIntegration,
        'Discounts cannot be saved online yet.',
      );
    }
    final err = BookingRules.validateDiscount(
      type: type,
      value: value,
      startAt: startAt,
      endAt: endAt,
    );
    if (err != null) return ActionResult.err(FailureCode.validation, err);
    if (title.trim().length < 3) {
      return ActionResult.err(FailureCode.validation, 'Enter a discount title.');
    }
    final offer = DiscountOffer(
      id: 'disc-${_uuid.v4().substring(0, 8)}',
      providerId: providerId,
      categoryId: categoryId,
      title: title.trim(),
      type: type,
      value: value,
      startAt: startAt,
      endAt: endAt,
      active: true,
      reviewStatus: ModerationStatus.pendingReview,
    );
    _commit(state.copyWith(discounts: [offer, ...state.discounts]));
    return ActionResult.ok(offer);
  }

  void toggleDiscountActive(String discountId, bool active) {
    _commit(
      state.copyWith(
        discounts: state.discounts
            .map((d) => d.id == discountId ? d.copyWith(active: active) : d)
            .toList(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BOOKING LIFECYCLE, EXPIRY & CONFLICT PREVENTION (Brief §6, §7, §13)
  // ---------------------------------------------------------------------------

  /// Marks any `pending_provider_response` bookings past `expiresAt` as expired.
  void sweepExpiredBookings({DateTime? clock}) {
    final now = clock ?? _now();
    if (_firebaseMode) {
      // Every device works this out itself, and the security rules refuse late
      // answers, so nothing has to be written.
      if (state.bookings.any((b) => BookingRules.isExpired(b, now))) {
        state = state.copyWith(
          bookings: [
            for (final b in state.bookings)
              BookingRules.isExpired(b, now)
                  ? b.copyWith(status: BookingStatus.expired)
                  : b,
          ],
        );
      }
      return;
    }
    bool changed = false;
    final events = <BookingEvent>[];
    final notifs = <AppNotification>[];

    final updated = state.bookings.map((b) {
      if (BookingRules.isExpired(b, now)) {
        changed = true;
        events.add(
          _event(
            b.id,
            'system',
            'FixMate Scheduler',
            BookingEventType.expired,
            'Request expired automatically after 24 hours with no provider decision.',
            now,
          ),
        );
        notifs.add(
          _notif(
            b.customerId,
            NotificationType.bookingExpired,
            'Booking #${b.bookingCode} expired (24h)',
            'No provider response was received within 24 hours. You can rebook or choose another professional.',
            b.id,
            now,
          ),
        );
        return b.copyWith(status: BookingStatus.expired, updatedAt: now);
      }
      return b;
    }).toList();

    if (changed) {
      _commit(
        state.copyWith(
          bookings: updated,
          bookingEvents: [...events, ...state.bookingEvents],
          notifications: [...notifs, ...state.notifications],
        ),
      );
    }
  }

  ActionResult<Booking> createBookingRequest({
    required String customerId,
    required String providerId,
    required ServiceCategoryId categoryId,
    required String description,
    required String addressSnapshot,
    required String areaLabel,
    required DateTime preferredStart,
    List<String> photoNotes = const [],
    String notes = '',
    String specialInstructions = '',
    bool urgent = false,
  }) {
    final now = _now();
    final customer = state.users.where((u) => u.id == customerId).firstOrNull;
    final providerUser = state.users.where((u) => u.id == providerId).firstOrNull;
    final providerProfile =
        state.providerProfiles.where((p) => p.userId == providerId).firstOrNull;

    if (customer == null || customer.role != UserRole.customer) {
      return ActionResult.err(
        FailureCode.unauthorized,
        'Only customer accounts can submit booking requests.',
      );
    }
    if (providerUser == null || providerProfile == null) {
      return ActionResult.err(FailureCode.notFound, 'Provider not found.');
    }
    if (!BookingRules.canProviderReceiveRequests(providerUser, providerProfile)) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'This provider is currently suspended or unverified and cannot receive new requests.',
      );
    }
    if (description.trim().length < 10) {
      return ActionResult.err(
        FailureCode.validation,
        'Please describe the problem in at least 10 characters.',
      );
    }
    if (addressSnapshot.trim().length < 5) {
      return ActionResult.err(
        FailureCode.validation,
        'Please select or enter a complete service address.',
      );
    }

    final windowError = SchedulingEngine.validateAdvanceWindow(
      preferredStart: preferredStart,
      now: now,
      providerMaxDays: providerProfile.maxAdvanceBookingDays,
      systemMaxDays: state.policy.maxAdvanceBookingDays,
    );
    if (windowError != null) {
      return ActionResult.err(FailureCode.policyViolation, windowError);
    }

    final rules = _rulesFor(providerId);
    final availError = SchedulingEngine.validateProviderAvailability(
      preferredStart: preferredStart,
      durationMinutes: providerProfile.avgServiceDurationMinutes,
      rules: rules,
    );
    if (availError != null) {
      return ActionResult.err(FailureCode.conflict, availError);
    }

    final conflict = SchedulingEngine.findConflictingBooking(
      preferredStart: preferredStart,
      durationMinutes: providerProfile.avgServiceDurationMinutes,
      existingProviderBookings:
          _scheduleOf(providerId),
      rules: rules,
    );
    if (conflict != null) {
      return ActionResult.err(
        FailureCode.conflict,
        'Time slot conflicts with an existing confirmed booking (#${conflict.bookingCode}) including buffer and travel time.',
      );
    }

    final id = _newId('bk');
    // Online, this device cannot count everyone's bookings.
    final code = _firebaseMode
        ? 'FM-${_uuid.v4().substring(0, 6).toUpperCase()}'
        : 'FM-${10460 + state.bookings.length}';
    final travelEstimate = SchedulingEngine.calculateTravelEstimatePkr(
      distanceKm: providerProfile.distanceKm,
      ratePerKmPkr: providerProfile.travelChargePerKmPkr,
    );

    final booking = Booking(
      id: id,
      bookingCode: code,
      customerId: customer.id,
      customerName: customer.fullName,
      providerId: providerProfile.userId,
      providerName: providerProfile.displayName,
      categoryId: categoryId,
      description: description.trim(),
      photoNotes: photoNotes,
      notes: notes.trim(),
      specialInstructions: specialInstructions.trim(),
      addressSnapshot: addressSnapshot.trim(),
      areaLabel: areaLabel.trim(),
      preferredStart: preferredStart,
      durationEstimateMinutes: providerProfile.avgServiceDurationMinutes,
      estimatedTravelChargePkr: travelEstimate,
      urgent: urgent,
      status: BookingStatus.pendingProviderResponse,
      expiresAt: now.add(
        Duration(hours: state.policy.pendingRequestExpiryHours),
      ),
      checkInStatus: CheckInStatus.notArrived,
      createdAt: now,
      updatedAt: now,
    );

    final ev = _event(
      id,
      customer.id,
      customer.fullName,
      BookingEventType.created,
      urgent
          ? 'Urgent priority request submitted (#$code). Not an emergency guarantee.'
          : 'Booking request submitted (#$code). Provider has 24 hours to respond.',
      now,
    );

    final notif = _notif(
      providerProfile.userId,
      urgent ? NotificationType.urgentRequest : NotificationType.newBookingRequest,
      urgent ? 'Urgent request #$code' : 'New booking request #$code',
      '${customer.fullName} requested ${FixMateCategories.byId(categoryId).label} service in ${areaLabel.trim()}.',
      id,
      now,
    );

    _commit(
      state.copyWith(
        bookings: [booking, ...state.bookings],
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(booking);
  }

  ActionResult<Booking> acceptBooking({
    required String bookingId,
    required String providerId,
  }) {
    sweepExpiredBookings();
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[idx];
    if (b.providerId != providerId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    if (b.status != BookingStatus.pendingProviderResponse) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'Only pending requests can be accepted (current: ${b.status.label}).',
      );
    }

    final rules = _rulesFor(providerId);
    final conflict = SchedulingEngine.findConflictingBooking(
      preferredStart: b.preferredStart,
      durationMinutes: b.durationEstimateMinutes,
      existingProviderBookings:
          _scheduleOf(providerId),
      rules: rules,
      excludeBookingId: b.id,
    );
    if (conflict != null) {
      return ActionResult.err(
        FailureCode.conflict,
        'Cannot confirm: overlaps #${conflict.bookingCode} after buffer & travel time.',
      );
    }

    final now = _now();
    final updated = b.copyWith(status: BookingStatus.confirmed, updatedAt: now);
    final bookings = [...state.bookings]..[idx] = updated;
    final ev = _event(
      b.id,
      providerId,
      b.providerName,
      BookingEventType.accepted,
      'Provider accepted booking request. Status is now Confirmed.',
      now,
    );
    final notif = _notif(
      b.customerId,
      NotificationType.bookingAccepted,
      'Booking #${b.bookingCode} confirmed',
      '${b.providerName} accepted your request.',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        bookings: bookings,
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(updated);
  }

  ActionResult<Booking> rejectBooking({
    required String bookingId,
    required String providerId,
    required String reason,
  }) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[idx];
    if (b.providerId != providerId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    if (b.status != BookingStatus.pendingProviderResponse) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'Only pending requests can be rejected.',
      );
    }
    final now = _now();
    final updated = b.copyWith(
      status: BookingStatus.rejected,
      cancellationReason: reason.trim(),
      updatedAt: now,
    );
    final bookings = [...state.bookings]..[idx] = updated;
    final ev = _event(
      b.id,
      providerId,
      b.providerName,
      BookingEventType.rejected,
      'Provider declined request.',
      now,
      reason: reason.trim(),
    );
    final notif = _notif(
      b.customerId,
      NotificationType.bookingRejected,
      'Booking #${b.bookingCode} declined',
      '${b.providerName} declined your request: ${reason.trim()}',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        bookings: bookings,
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(updated);
  }

  ActionResult<Booking> cancelBooking({
    required String bookingId,
    required String actorId,
    required String reason,
  }) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[idx];
    if (b.customerId != actorId && b.providerId != actorId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    if (reason.trim().length < 5) {
      return ActionResult.err(
        FailureCode.validation,
        'Cancellation reason is required (minimum 5 characters).',
      );
    }
    final now = _now();
    final eval = BookingRules.evaluateCancellation(
      booking: b,
      now: now,
      policy: state.policy,
    );
    if (!eval.allowed) {
      return ActionResult.err(FailureCode.policyViolation, eval.message);
    }
    final actor = state.users.firstWhere((u) => u.id == actorId);
    final updated = b.copyWith(
      status: BookingStatus.cancelled,
      cancelledById: actorId,
      cancellationReason: reason.trim(),
      clearReschedule: true,
      updatedAt: now,
    );
    final bookings = [...state.bookings]..[idx] = updated;
    final recipientId = actorId == b.customerId ? b.providerId : b.customerId;
    final ev = _event(
      b.id,
      actorId,
      actor.fullName,
      BookingEventType.cancelled,
      'Booking cancelled by ${actor.fullName}. ${eval.message}',
      now,
      reason: reason.trim(),
    );
    final notif = _notif(
      recipientId,
      NotificationType.bookingCancelled,
      'Booking #${b.bookingCode} cancelled',
      '${actor.fullName} cancelled: ${reason.trim()}',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        bookings: bookings,
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(updated);
  }

  // ---------------------------------------------------------------------------
  // MUTUAL RESCHEDULING (Brief §7, §13)
  // ---------------------------------------------------------------------------

  ActionResult<Booking> proposeReschedule({
    required String bookingId,
    required String actorId,
    required DateTime proposedStart,
    required String reason,
  }) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[idx];
    if (b.customerId != actorId && b.providerId != actorId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    if (b.status != BookingStatus.confirmed &&
        b.status != BookingStatus.pendingProviderResponse) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'Only pending or confirmed bookings can be rescheduled.',
      );
    }
    final providerProfile = state.providerProfiles
        .where((p) => p.userId == b.providerId)
        .firstOrNull;
    final now = _now();
    final windowErr = SchedulingEngine.validateAdvanceWindow(
      preferredStart: proposedStart,
      now: now,
      providerMaxDays: providerProfile?.maxAdvanceBookingDays ??
          state.policy.maxAdvanceBookingDays,
      systemMaxDays: state.policy.maxAdvanceBookingDays,
    );
    if (windowErr != null) {
      return ActionResult.err(FailureCode.policyViolation, windowErr);
    }
    final rules = _rulesFor(b.providerId);
    final availErr = SchedulingEngine.validateProviderAvailability(
      preferredStart: proposedStart,
      durationMinutes: b.durationEstimateMinutes,
      rules: rules,
    );
    if (availErr != null) {
      return ActionResult.err(FailureCode.conflict, availErr);
    }
    final conflict = SchedulingEngine.findConflictingBooking(
      preferredStart: proposedStart,
      durationMinutes: b.durationEstimateMinutes,
      existingProviderBookings:
          _scheduleOf(b.providerId),
      rules: rules,
      excludeBookingId: b.id,
    );
    if (conflict != null) {
      return ActionResult.err(
        FailureCode.conflict,
        'Proposed slot conflicts with #${conflict.bookingCode}.',
      );
    }
    final actor = state.users.firstWhere((u) => u.id == actorId);
    final req = RescheduleRequest(
      id: _newId('rs'),
      proposedById: actorId,
      proposedByRole: actor.role,
      proposedStart: proposedStart,
      reason: reason.trim(),
      status: RescheduleStatus.pending,
      createdAt: now,
    );
    final updated = b.copyWith(rescheduleRequest: req, updatedAt: now);
    final bookings = [...state.bookings]..[idx] = updated;
    final recipientId = actorId == b.customerId ? b.providerId : b.customerId;
    final ev = _event(
      b.id,
      actorId,
      actor.fullName,
      BookingEventType.rescheduleProposed,
      'Proposed reschedule (awaiting other party confirmation).',
      now,
      reason: reason.trim(),
    );
    final notif = _notif(
      recipientId,
      NotificationType.rescheduleProposed,
      'Reschedule requested for #${b.bookingCode}',
      '${actor.fullName} proposed a new time. Accept or decline inside booking details.',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        bookings: bookings,
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(updated);
  }

  ActionResult<Booking> respondToReschedule({
    required String bookingId,
    required String actorId,
    required bool accept,
  }) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[idx];
    final req = b.rescheduleRequest;
    if (req == null || req.status != RescheduleStatus.pending) {
      return ActionResult.err(
        FailureCode.notFound,
        'No pending reschedule proposal found.',
      );
    }
    if (req.proposedById == actorId) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'Rescheduling requires mutual confirmation from the other party.',
      );
    }
    final now = _now();
    if (accept) {
      final rules = _rulesFor(b.providerId);
      final conflict = SchedulingEngine.findConflictingBooking(
        preferredStart: req.proposedStart,
        durationMinutes: b.durationEstimateMinutes,
        existingProviderBookings:
            _scheduleOf(b.providerId),
        rules: rules,
        excludeBookingId: b.id,
      );
      if (conflict != null) {
        return ActionResult.err(
          FailureCode.conflict,
          'Cannot accept reschedule: slot now conflicts with #${conflict.bookingCode}.',
        );
      }
    }

    final actor = state.users.firstWhere((u) => u.id == actorId);
    final updated = b.copyWith(
      preferredStart: accept ? req.proposedStart : b.preferredStart,
      rescheduleRequest: req.copyWith(
        status: accept ? RescheduleStatus.accepted : RescheduleStatus.declined,
        respondedAt: now,
      ),
      updatedAt: now,
    );
    final bookings = [...state.bookings]..[idx] = updated;
    final ev = _event(
      b.id,
      actorId,
      actor.fullName,
      accept
          ? BookingEventType.rescheduleAccepted
          : BookingEventType.rescheduleDeclined,
      accept
          ? 'Reschedule mutually accepted; schedule updated.'
          : 'Reschedule declined; original schedule preserved.',
      now,
    );
    final notif = _notif(
      req.proposedById,
      NotificationType.rescheduleDecision,
      accept
          ? 'Reschedule accepted (#${b.bookingCode})'
          : 'Reschedule declined (#${b.bookingCode})',
      '${actor.fullName} ${accept ? 'accepted' : 'declined'} the proposed time.',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        bookings: bookings,
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(updated);
  }

  // ---------------------------------------------------------------------------
  // ARRIVAL CHECK-IN, SERVICE START & COMPLETION (Brief §7)
  // ---------------------------------------------------------------------------

  ActionResult<Booking> markProviderArrived({
    required String bookingId,
    required String providerId,
  }) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[idx];
    if (b.providerId != providerId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    if (b.status != BookingStatus.confirmed) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'Booking must be confirmed before marking arrived.',
      );
    }
    final now = _now();
    final updated = b.copyWith(
      status: BookingStatus.providerArrived,
      checkInStatus: CheckInStatus.providerReportedArrived,
      providerArrivedAt: now,
      updatedAt: now,
    );
    final bookings = [...state.bookings]..[idx] = updated;
    final ev = _event(
      b.id,
      providerId,
      b.providerName,
      BookingEventType.providerArrived,
      'Provider recorded arrival. Customer prompted to confirm (non-blocking).',
      now,
    );
    final notif = _notif(
      b.customerId,
      NotificationType.arrivalCheckIn,
      '${b.providerName} marked Arrived',
      'Please confirm provider arrival for #${b.bookingCode}, or report a disagreement.',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        bookings: bookings,
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(updated);
  }

  ActionResult<Booking> respondArrivalCheckIn({
    required String bookingId,
    required String customerId,
    required bool confirm,
    String reason = '',
  }) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[idx];
    if (b.customerId != customerId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    final now = _now();
    final updated = b.copyWith(
      checkInStatus: confirm
          ? CheckInStatus.customerConfirmed
          : CheckInStatus.disputedByCustomer,
      customerConfirmedArrivalAt: confirm ? now : b.customerConfirmedArrivalAt,
      arrivalDisputeReason: confirm ? null : reason.trim(),
      updatedAt: now,
    );
    final bookings = [...state.bookings]..[idx] = updated;
    final ev = _event(
      b.id,
      customerId,
      b.customerName,
      confirm
          ? BookingEventType.arrivalConfirmed
          : BookingEventType.arrivalDisputed,
      confirm
          ? 'Customer confirmed provider arrival.'
          : 'Customer reported arrival disagreement (logged for review).',
      now,
      reason: confirm ? null : reason.trim(),
    );
    _commit(
      state.copyWith(
        bookings: bookings,
        bookingEvents: [ev, ...state.bookingEvents],
      ),
    );
    return ActionResult.ok(updated);
  }

  ActionResult<Booking> startService({
    required String bookingId,
    required String providerId,
  }) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[idx];
    if (b.providerId != providerId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    if (b.status != BookingStatus.providerArrived &&
        b.status != BookingStatus.confirmed) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'Cannot start service from current status.',
      );
    }
    final now = _now();
    final updated = b.copyWith(
      status: BookingStatus.inProgress,
      startedAt: now,
      providerArrivedAt: b.providerArrivedAt ?? now,
      updatedAt: now,
    );
    final bookings = [...state.bookings]..[idx] = updated;
    final ev = _event(
      b.id,
      providerId,
      b.providerName,
      BookingEventType.serviceStarted,
      'Service work started.',
      now,
    );
    final notif = _notif(
      b.customerId,
      NotificationType.serviceStarted,
      'Service started (#${b.bookingCode})',
      '${b.providerName} has started work.',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        bookings: bookings,
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(updated);
  }

  ActionResult<Booking> completeService({
    required String bookingId,
    required String providerId,
  }) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[idx];
    if (b.providerId != providerId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    if (b.status != BookingStatus.inProgress) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'Start the service before marking it completed.',
      );
    }
    final now = _now();
    final updated = b.copyWith(
      status: BookingStatus.completed,
      completedAt: now,
      updatedAt: now,
    );
    final bookings = [...state.bookings]..[idx] = updated;

    final pIdx =
        state.providerProfiles.indexWhere((p) => p.userId == providerId);
    final profiles = [...state.providerProfiles];
    if (pIdx >= 0) {
      profiles[pIdx] = profiles[pIdx].copyWith(
        completedJobsCount: profiles[pIdx].completedJobsCount + 1,
      );
    }

    final ev = _event(
      b.id,
      providerId,
      b.providerName,
      BookingEventType.serviceCompleted,
      'Service marked completed. Cash receipt and customer review now enabled.',
      now,
    );
    final notif = _notif(
      b.customerId,
      NotificationType.serviceCompleted,
      'Service completed (#${b.bookingCode})',
      'You can now view your receipt and leave a review for ${b.providerName}.',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        bookings: bookings,
        providerProfiles: profiles,
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(updated);
  }

  // ---------------------------------------------------------------------------
  // PRICE PROPOSALS (Brief §8, §13)
  // ---------------------------------------------------------------------------

  ActionResult<PriceProposal> proposeFinalPrice({
    required String bookingId,
    required String providerId,
    required int serviceVisitPkr,
    required int laborWorkPkr,
    int travelChargePkr = 0,
    int discountAmountPkr = 0,
    String note = '',
  }) {
    final bIdx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (bIdx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[bIdx];
    if (b.providerId != providerId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    if (b.status.isTerminal) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'Cannot propose a price for a finished or cancelled booking.',
      );
    }
    if (serviceVisitPkr < 0 || laborWorkPkr < 0 || travelChargePkr < 0) {
      return ActionResult.err(
        FailureCode.validation,
        'Charge values cannot be negative.',
      );
    }
    final total =
        serviceVisitPkr + laborWorkPkr + travelChargePkr - discountAmountPkr;
    if (total <= 0) {
      return ActionResult.err(
        FailureCode.validation,
        'Total proposed price must exceed Rs. 0.',
      );
    }
    final now = _now();
    // Supersede any previously pending proposal
    final existing = state.priceProposals.map((p) {
      if (p.bookingId == bookingId && p.status == ProposalStatus.pending) {
        return p.copyWith(status: ProposalStatus.superseded, respondedAt: now);
      }
      return p;
    }).toList();

    final proposal = PriceProposal(
      id: _newId('pp'),
      bookingId: bookingId,
      providerId: providerId,
      serviceVisitPkr: serviceVisitPkr,
      laborWorkPkr: laborWorkPkr,
      travelChargePkr: travelChargePkr,
      discountAmountPkr: discountAmountPkr,
      note: note.trim(),
      status: ProposalStatus.pending,
      proposedAt: now,
    );

    final ev = _event(
      b.id,
      providerId,
      b.providerName,
      BookingEventType.priceProposed,
      'Proposed final price Rs. ${proposal.totalPkr} (requires explicit customer approval).',
      now,
      reason: note.trim().isEmpty ? null : note.trim(),
    );
    final notif = _notif(
      b.customerId,
      NotificationType.priceProposed,
      'Price proposal: Rs. ${proposal.totalPkr}',
      '${b.providerName} sent a final price breakdown for #${b.bookingCode}. Review and approve or decline.',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        priceProposals: [proposal, ...existing],
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(proposal);
  }

  ActionResult<PriceProposal> respondToPriceProposal({
    required String proposalId,
    required String customerId,
    required bool approve,
  }) {
    final pIdx = state.priceProposals.indexWhere((p) => p.id == proposalId);
    if (pIdx < 0) return ActionResult.err(FailureCode.notFound, 'Proposal not found.');
    final proposal = state.priceProposals[pIdx];
    final bIdx = state.bookings.indexWhere((b) => b.id == proposal.bookingId);
    if (bIdx < 0) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    final b = state.bookings[bIdx];
    if (b.customerId != customerId) {
      return ActionResult.err(
        FailureCode.forbidden,
        'Only the booking customer can approve or decline the final price.',
      );
    }
    if (proposal.status != ProposalStatus.pending) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'This proposal has already been handled.',
      );
    }
    final now = _now();
    final updatedProp = proposal.copyWith(
      status: approve ? ProposalStatus.accepted : ProposalStatus.rejected,
      respondedAt: now,
    );
    final proposals = [...state.priceProposals]..[pIdx] = updatedProp;

    final bookings = [...state.bookings];
    if (approve) {
      bookings[bIdx] = b.copyWith(
        acceptedPricePkr: updatedProp.totalPkr,
        updatedAt: now,
      );
    }
    final ev = _event(
      b.id,
      customerId,
      b.customerName,
      approve ? BookingEventType.priceAccepted : BookingEventType.priceDeclined,
      approve
          ? 'Customer approved final price Rs. ${updatedProp.totalPkr}.'
          : 'Customer declined proposed price Rs. ${updatedProp.totalPkr}.',
      now,
    );
    final notif = _notif(
      b.providerId,
      NotificationType.priceDecision,
      approve
          ? 'Price approved (#${b.bookingCode})'
          : 'Price declined (#${b.bookingCode})',
      '${b.customerName} ${approve ? 'approved' : 'declined'} Rs. ${updatedProp.totalPkr}.',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        priceProposals: proposals,
        bookings: bookings,
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(updatedProp);
  }

  // ---------------------------------------------------------------------------
  // PAYMENTS & RECEIPTS (Brief §8, §13)
  // ---------------------------------------------------------------------------

  ActionResult<ReceiptRecord> recordCashPayment({
    required String bookingId,
    required String providerId,
  }) {
    final b = state.bookings.where((x) => x.id == bookingId).firstOrNull;
    if (b == null) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    if (b.providerId != providerId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    if (b.acceptedPricePkr == null || b.acceptedPricePkr! <= 0) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'Customer must approve a final price before recording a cash receipt.',
      );
    }
    if (state.payments.any((p) => p.bookingId == bookingId)) {
      return ActionResult.err(
        FailureCode.conflict,
        'A payment record already exists for #${b.bookingCode}.',
      );
    }
    final now = _now();
    final payId = _newId('pay');
    final rcptNum = 'RCPT-${now.year}-${b.bookingCode.replaceAll('FM-', '')}';

    final payment = PaymentRecord(
      id: payId,
      bookingId: b.id,
      bookingCode: b.bookingCode,
      payerId: b.customerId,
      payerName: b.customerName,
      payeeId: b.providerId,
      payeeName: b.providerName,
      method: PaymentMethod.cash,
      amountPkr: b.acceptedPricePkr!,
      gateway: 'Cash Receipt',
      gatewayReference: 'CASH-${b.bookingCode.replaceAll('FM-', '')}',
      status: PaymentStatus.recordedCash,
      createdAt: now,
      recordedById: providerId,
    );
    final receipt = ReceiptRecord(
      id: _newId('rcpt'),
      paymentId: payId,
      bookingId: b.id,
      bookingCode: b.bookingCode,
      receiptNumber: rcptNum,
      customerName: b.customerName,
      providerName: b.providerName,
      serviceLabel: FixMateCategories.byId(b.categoryId).label,
      method: PaymentMethod.cash,
      amountPkr: b.acceptedPricePkr!,
      statusLabel: 'Paid (Cash)',
      issuedAt: now,
    );
    final ev = _event(
      b.id,
      providerId,
      b.providerName,
      BookingEventType.paymentRecorded,
      'Cash payment of Rs. ${b.acceptedPricePkr} recorded; receipt $rcptNum issued.',
      now,
    );
    final notif = _notif(
      b.customerId,
      NotificationType.paymentReceipt,
      'Cash receipt issued ($rcptNum)',
      '${b.providerName} recorded Rs. ${b.acceptedPricePkr} cash payment for #${b.bookingCode}.',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        payments: [payment, ...state.payments],
        receipts: [receipt, ...state.receipts],
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(receipt);
  }

  /// Never fakes digital success. Calls the configured gateway adapter and
  /// returns `unconfiguredIntegration` until real server verification is live.
  Future<ActionResult<String>> attemptDigitalPayment({
    required String bookingId,
    required String customerId,
  }) async {
    final b = state.bookings.where((x) => x.id == bookingId).firstOrNull;
    if (b == null) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    if (b.customerId != customerId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    final adapter = ref.read(paymentGatewayAdapterProvider);
    final user = state.users.firstWhere((u) => u.id == customerId);
    final res = await adapter.initiateDigitalPayment(
      bookingId: bookingId,
      amountPkr: b.acceptedPricePkr ?? 0,
      customerEmail: user.email,
    );
    if (!res.configured) {
      return ActionResult.err(FailureCode.unconfiguredIntegration, res.message);
    }
    return ActionResult.ok(res.message);
  }

  // ---------------------------------------------------------------------------
  // REVIEWS, DISPUTES & NO-SHOW REPORTS (Brief §7, §8, §9)
  // ---------------------------------------------------------------------------

  ActionResult<ReviewRecord> submitReview({
    required String bookingId,
    required String customerId,
    required int rating,
    required String comment,
  }) {
    final b = state.bookings.where((x) => x.id == bookingId).firstOrNull;
    if (b == null) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    if (!BookingRules.canSubmitReview(
      booking: b,
      actorId: customerId,
      existingReviews: state.reviews,
    )) {
      return ActionResult.err(
        FailureCode.policyViolation,
        'Only one review is permitted per completed booking.',
      );
    }
    if (rating < 1 || rating > 5) {
      return ActionResult.err(FailureCode.validation, 'Select 1 to 5 stars.');
    }
    final now = _now();
    final review = ReviewRecord(
      // Online, the booking's ID allows only one review per booking.
      id: _firebaseMode ? bookingId : _newId('rev'),
      bookingId: bookingId,
      customerId: customerId,
      customerName: b.customerName,
      providerId: b.providerId,
      rating: rating,
      comment: comment.trim(),
      moderationStatus: ModerationStatus.approved,
      createdAt: now,
    );
    final nextReviews = [review, ...state.reviews];
    final nextProfiles = _firebaseMode
        ? _addRating(b.providerId, rating)
        : _recomputeProviderRating(b.providerId, nextReviews);
    final ev = _event(
      b.id,
      customerId,
      b.customerName,
      BookingEventType.reviewSubmitted,
      'Customer submitted a $rating-star review.',
      now,
    );
    _commit(
      state.copyWith(
        reviews: nextReviews,
        providerProfiles: nextProfiles,
        bookingEvents: [ev, ...state.bookingEvents],
      ),
    );
    return ActionResult.ok(review);
  }

  ActionResult<ComplaintDispute> submitDispute({
    required String bookingId,
    required String reporterId,
    required DisputeCategory category,
    required String description,
    String? attachmentNote,
  }) {
    final b = state.bookings.where((x) => x.id == bookingId).firstOrNull;
    if (b == null) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    if (description.trim().length < 10) {
      return ActionResult.err(
        FailureCode.validation,
        'Provide at least 10 characters explaining the issue.',
      );
    }
    final reporter = state.users.firstWhere((u) => u.id == reporterId);
    final now = _now();
    final dispute = ComplaintDispute(
      id: _newId('dsp', 6),
      bookingId: b.id,
      bookingCode: b.bookingCode,
      reporterId: reporterId,
      reporterName: reporter.fullName,
      category: category,
      description: description.trim(),
      attachmentNote:
          attachmentNote?.trim().isEmpty == true ? null : attachmentNote?.trim(),
      status: DisputeStatus.open,
      createdAt: now,
    );
    final ev = _event(
      b.id,
      reporterId,
      reporter.fullName,
      BookingEventType.disputeFiled,
      'Dispute filed: ${category.label} (awaiting Admin review).',
      now,
    );
    _commit(
      state.copyWith(
        disputes: [dispute, ...state.disputes],
        bookingEvents: [ev, ...state.bookingEvents],
      ),
    );
    return ActionResult.ok(dispute);
  }

  ActionResult<NoShowReport> submitNoShowReport({
    required String bookingId,
    required String reporterId,
    required String reason,
  }) {
    final b = state.bookings.where((x) => x.id == bookingId).firstOrNull;
    if (b == null) return ActionResult.err(FailureCode.notFound, 'Booking not found.');
    if (b.customerId != reporterId && b.providerId != reporterId) {
      return ActionResult.err(FailureCode.forbidden, 'Not authorized.');
    }
    if (reason.trim().length < 10) {
      return ActionResult.err(
        FailureCode.validation,
        'Provide a clear reason (at least 10 characters).',
      );
    }
    final reporter = state.users.firstWhere((u) => u.id == reporterId);
    final reportedId = reporterId == b.customerId ? b.providerId : b.customerId;
    final reportedName =
        reporterId == b.customerId ? b.providerName : b.customerName;
    final now = _now();
    final report = NoShowReport(
      id: _newId('ns', 6),
      bookingId: b.id,
      bookingCode: b.bookingCode,
      reporterId: reporterId,
      reporterName: reporter.fullName,
      reporterRole: reporter.role,
      reportedUserId: reportedId,
      reportedUserName: reportedName,
      reason: reason.trim(),
      reviewStatus: NoShowReviewStatus.submitted,
      createdAt: now,
    );
    final ev = _event(
      b.id,
      reporterId,
      reporter.fullName,
      BookingEventType.noShowReported,
      'No-show report submitted. Requires Admin review — not proof or automatic warning.',
      now,
      reason: reason.trim(),
    );
    final notif = _notif(
      reportedId,
      NotificationType.noShowReport,
      'No-show report received (#${b.bookingCode})',
      'A no-show report was submitted for Admin review. No warning is issued without a confirmed finding.',
      b.id,
      now,
    );
    _commit(
      state.copyWith(
        noShowReports: [report, ...state.noShowReports],
        bookingEvents: [ev, ...state.bookingEvents],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(report);
  }

  // ---------------------------------------------------------------------------
  // NOTIFICATIONS
  // ---------------------------------------------------------------------------

  void markNotificationRead(String notifId) {
    final now = _now();
    _commit(
      state.copyWith(
        notifications: state.notifications
            .map((n) => n.id == notifId ? n.copyWith(readAt: n.readAt ?? now) : n)
            .toList(),
      ),
    );
  }

  void markAllNotificationsRead(String userId) {
    final now = _now();
    _commit(
      state.copyWith(
        notifications: state.notifications
            .map(
              (n) => (n.userId == userId && !n.isRead) ? n.copyWith(readAt: now) : n,
            )
            .toList(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ADMIN ACTIONS (Brief §11 — NO routine booking approval or silent price edits!)
  // ---------------------------------------------------------------------------

  ActionResult<void> adminSetAccountStatus({
    required String adminId,
    required String targetUserId,
    required AccountStatus newStatus,
    required String reason,
  }) {
    final admin = _requireAdmin(adminId);
    if (admin == null) {
      return ActionResult.err(FailureCode.forbidden, 'Admin privileges required.');
    }
    if (reason.trim().length < 5) {
      return ActionResult.err(
        FailureCode.validation,
        'Audit reason is required for account status changes.',
      );
    }
    final idx = state.users.indexWhere((u) => u.id == targetUserId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'User not found.');
    final target = state.users[idx];
    final now = _now();
    final updated = target.copyWith(accountStatus: newStatus, updatedAt: now);
    final users = [...state.users]..[idx] = updated;
    final log = _audit(
      admin,
      newStatus == AccountStatus.suspended
          ? 'ACCOUNT_SUSPENDED'
          : 'ACCOUNT_STATUS_UPDATED',
      'user',
      target.id,
      reason.trim(),
      '${target.accountStatus.name} -> ${newStatus.name}',
      now,
    );
    final notif = _notif(
      target.id,
      NotificationType.accountStatusChanged,
      'Account status: ${newStatus.label}',
      reason.trim(),
      target.id,
      now,
    );
    _commit(
      state.copyWith(
        users: users,
        auditLogs: [log, ...state.auditLogs],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(null);
  }

  ActionResult<void> adminUpdateCategory({
    required String adminId,
    required ServiceCategoryId categoryId,
    required String description,
    required bool active,
    required String reason,
  }) {
    final admin = _requireAdmin(adminId);
    if (admin == null) {
      return ActionResult.err(FailureCode.forbidden, 'Admin privileges required.');
    }
    final idx = state.categories.indexWhere((c) => c.id == categoryId);
    if (idx < 0) {
      return ActionResult.err(
        FailureCode.notFound,
        'Only the four initial service categories are supported.',
      );
    }
    final prev = state.categories[idx];
    final next = prev.copyWith(description: description.trim(), active: active);
    final categories = [...state.categories]..[idx] = next;
    final now = _now();
    final log = _audit(
      admin,
      'CATEGORY_UPDATED',
      'service_category',
      categoryId.name,
      reason.trim(),
      'active=${prev.active} -> active=$active',
      now,
    );
    _commit(
      state.copyWith(
        categories: categories,
        auditLogs: [log, ...state.auditLogs],
      ),
    );
    return ActionResult.ok(null);
  }

  ActionResult<void> adminModeratePortfolio({
    required String adminId,
    required String itemId,
    required ModerationStatus status,
    required String reason,
  }) {
    final admin = _requireAdmin(adminId);
    if (admin == null) {
      return ActionResult.err(FailureCode.forbidden, 'Admin privileges required.');
    }
    final idx = state.portfolioItems.indexWhere((p) => p.id == itemId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Item not found.');
    final prev = state.portfolioItems[idx];
    final list = [...state.portfolioItems]
      ..[idx] = prev.copyWith(moderationStatus: status);
    final now = _now();
    final log = _audit(
      admin,
      'PORTFOLIO_MODERATED',
      'portfolio',
      itemId,
      reason.trim(),
      '${prev.moderationStatus.name} -> ${status.name}',
      now,
    );
    _commit(
      state.copyWith(
        portfolioItems: list,
        auditLogs: [log, ...state.auditLogs],
      ),
    );
    return ActionResult.ok(null);
  }

  ActionResult<void> adminModerateDiscount({
    required String adminId,
    required String discountId,
    required ModerationStatus status,
    required String reason,
  }) {
    final admin = _requireAdmin(adminId);
    if (admin == null) {
      return ActionResult.err(FailureCode.forbidden, 'Admin privileges required.');
    }
    final idx = state.discounts.indexWhere((d) => d.id == discountId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Discount not found.');
    final prev = state.discounts[idx];
    final list = [...state.discounts]
      ..[idx] = prev.copyWith(
        reviewStatus: status,
        active: status == ModerationStatus.removed ? false : prev.active,
      );
    final now = _now();
    final log = _audit(
      admin,
      'DISCOUNT_MODERATED',
      'discount',
      discountId,
      reason.trim(),
      '${prev.reviewStatus.name} -> ${status.name}',
      now,
    );
    _commit(
      state.copyWith(
        discounts: list,
        auditLogs: [log, ...state.auditLogs],
      ),
    );
    return ActionResult.ok(null);
  }

  ActionResult<void> adminResolveDispute({
    required String adminId,
    required String disputeId,
    required DisputeStatus status,
    required String resolution,
  }) {
    final admin = _requireAdmin(adminId);
    if (admin == null) {
      return ActionResult.err(FailureCode.forbidden, 'Admin privileges required.');
    }
    if (resolution.trim().length < 5) {
      return ActionResult.err(
        FailureCode.validation,
        'Provide a resolution note for the record.',
      );
    }
    final idx = state.disputes.indexWhere((d) => d.id == disputeId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Dispute not found.');
    final prev = state.disputes[idx];
    final now = _now();
    final list = [...state.disputes]
      ..[idx] = prev.copyWith(
        status: status,
        adminResolution: resolution.trim(),
        resolvedAt: now,
      );
    final log = _audit(
      admin,
      'DISPUTE_UPDATED',
      'dispute',
      disputeId,
      resolution.trim(),
      '${prev.status.name} -> ${status.name}',
      now,
    );
    final notif = _notif(
      prev.reporterId,
      NotificationType.disputeUpdate,
      'Dispute update (#${prev.bookingCode})',
      'Status: ${status.label}. Note: ${resolution.trim()}',
      prev.bookingId,
      now,
    );
    _commit(
      state.copyWith(
        disputes: list,
        auditLogs: [log, ...state.auditLogs],
        notifications: [notif, ...state.notifications],
      ),
    );
    return ActionResult.ok(null);
  }

  /// Warning is issued STRICTLY after a confirmed Admin finding (Brief §7, §13).
  ActionResult<void> adminReviewNoShowReport({
    required String adminId,
    required String reportId,
    required NoShowReviewStatus findingStatus,
    required String findingNote,
  }) {
    final admin = _requireAdmin(adminId);
    if (admin == null) {
      return ActionResult.err(FailureCode.forbidden, 'Admin privileges required.');
    }
    if (findingNote.trim().length < 5) {
      return ActionResult.err(
        FailureCode.validation,
        'Provide a documented finding note.',
      );
    }
    final idx = state.noShowReports.indexWhere((r) => r.id == reportId);
    if (idx < 0) return ActionResult.err(FailureCode.notFound, 'Report not found.');
    final prev = state.noShowReports[idx];
    final now = _now();
    final issueWarning = findingStatus == NoShowReviewStatus.confirmed &&
        prev.warningIssuedAt == null;

    final updatedReport = prev.copyWith(
      reviewStatus: findingStatus,
      adminFinding: findingNote.trim(),
      warningIssuedAt: issueWarning ? now : prev.warningIssuedAt,
    );
    final reports = [...state.noShowReports]..[idx] = updatedReport;

    final users = [...state.users];
    final notifs = <AppNotification>[];
    if (issueWarning) {
      final uIdx = users.indexWhere((u) => u.id == prev.reportedUserId);
      if (uIdx >= 0) {
        users[uIdx] = users[uIdx].copyWith(
          warningCount: users[uIdx].warningCount + 1,
          updatedAt: now,
        );
      }
      notifs.add(
        _notif(
          prev.reportedUserId,
          NotificationType.warningIssued,
          'Confirmed no-show warning (#${prev.bookingCode})',
          'Admin confirmed the no-show report: ${findingNote.trim()}',
          prev.bookingId,
          now,
        ),
      );
    }
    notifs.add(
      _notif(
        prev.reporterId,
        NotificationType.noShowReport,
        'No-show review completed (#${prev.bookingCode})',
        'Finding: ${findingStatus.label}. ${findingNote.trim()}',
        prev.bookingId,
        now,
      ),
    );
    final log = _audit(
      admin,
      issueWarning ? 'NOSHOW_CONFIRMED_WARNING' : 'NOSHOW_REVIEWED',
      'no_show_report',
      reportId,
      findingNote.trim(),
      '${prev.reviewStatus.name} -> ${findingStatus.name}',
      now,
    );
    _commit(
      state.copyWith(
        noShowReports: reports,
        users: users,
        auditLogs: [log, ...state.auditLogs],
        notifications: [...notifs, ...state.notifications],
      ),
    );
    return ActionResult.ok(null);
  }

  ActionResult<void> adminUpdatePolicy({
    required String adminId,
    required ConfigurablePolicy policy,
    required String reason,
  }) {
    final admin = _requireAdmin(adminId);
    if (admin == null) {
      return ActionResult.err(FailureCode.forbidden, 'Admin privileges required.');
    }
    final prev = state.policy;
    final now = _now();
    final log = _audit(
      admin,
      'POLICY_UPDATED',
      'settings',
      'system_policy',
      reason.trim(),
      'maxAdvance=${prev.maxAdvanceBookingDays}->${policy.maxAdvanceBookingDays}, '
          'cutoff=${prev.cancellationCutoffHours}h->${policy.cancellationCutoffHours}h, '
          'fee=${prev.cancellationFeePkr}->${policy.cancellationFeePkr}',
      now,
    );
    _commit(
      state.copyWith(
        policy: policy,
        auditLogs: [log, ...state.auditLogs],
      ),
    );
    return ActionResult.ok(null);
  }

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------

  AppUser? _requireAdmin(String adminId) {
    final u = state.users.where((x) => x.id == adminId).firstOrNull;
    if (u == null || u.role != UserRole.admin) return null;
    return u;
  }

  AvailabilityRules _rulesFor(String providerId) {
    return state.availabilityRules.firstWhere(
      (r) => r.providerId == providerId,
      orElse: () => AvailabilityRules(
        providerId: providerId,
        weeklySchedule: DemoSeedData.defaultWeeklySchedule(),
        bufferMinutes: state.policy.defaultServiceBufferMinutes,
        minimumGapMinutes: state.policy.defaultMinimumGapMinutes,
      ),
    );
  }

  /// The provider's jobs, plus times that others have already booked. The
  /// other bookings are private, so only their time is known here.
  List<Booking> _scheduleOf(String providerId) {
    final known =
        state.bookings.where((b) => b.providerId == providerId).toList();
    final ids = {for (final b in known) b.id};
    return [
      ...known,
      for (final s in _busySlots)
        if (s.providerId == providerId && !ids.contains(s.bookingId))
          Booking(
            id: s.bookingId,
            bookingCode: 'BUSY',
            customerId: '',
            customerName: '',
            providerId: providerId,
            providerName: '',
            categoryId: ServiceCategoryId.electrician,
            description: '',
            addressSnapshot: '',
            areaLabel: '',
            preferredStart: s.start,
            durationEstimateMinutes: s.end.difference(s.start).inMinutes,
            estimatedTravelChargePkr: 0,
            urgent: false,
            status: BookingStatus.confirmed,
            expiresAt: s.end,
            checkInStatus: CheckInStatus.notArrived,
            createdAt: s.start,
            updatedAt: s.start,
          ),
    ];
  }

  /// Online, this device may not have every review, so it extends the server's
  /// average instead of recalculating it. The security rules check the result.
  List<ProviderProfile> _addRating(String providerId, int rating) => [
        for (final p in state.providerProfiles)
          p.userId == providerId
              ? p.copyWith(
                  ratingAggregate:
                      (p.ratingAggregate * p.reviewCount + rating) /
                          (p.reviewCount + 1),
                  reviewCount: p.reviewCount + 1,
                )
              : p,
      ];

  List<ProviderProfile> _recomputeProviderRating(
    String providerId,
    List<ReviewRecord> allReviews,
  ) {
    final pReviews = allReviews.where((r) => r.providerId == providerId).toList();
    final (avg, count) = BookingRules.recalculateRating(pReviews);
    return state.providerProfiles.map((p) {
      if (p.userId == providerId) {
        return p.copyWith(ratingAggregate: avg, reviewCount: count);
      }
      return p;
    }).toList();
  }

  BookingEvent _event(
    String bookingId,
    String actorId,
    String actorName,
    BookingEventType type,
    String summary,
    DateTime now, {
    String? reason,
  }) =>
      BookingEvent(
        id: _newId('ev'),
        bookingId: bookingId,
        actorId: actorId,
        actorName: actorName,
        eventType: type,
        summary: summary,
        reason: reason,
        createdAt: now,
      );

  AppNotification _notif(
    String userId,
    NotificationType type,
    String title,
    String body,
    String relatedEntityId,
    DateTime now,
  ) =>
      AppNotification(
        id: _newId('notif'),
        userId: userId,
        type: type,
        title: title,
        body: body,
        relatedEntityId: relatedEntityId,
        createdAt: now,
      );

  AdminAuditLog _audit(
    AppUser admin,
    String action,
    String entityType,
    String entityId,
    String reason,
    String beforeAfter,
    DateTime now,
  ) =>
      AdminAuditLog(
        id: _newId('log'),
        adminId: admin.id,
        adminName: admin.fullName,
        action: action,
        entityType: entityType,
        entityId: entityId,
        reason: reason,
        beforeAfter: beforeAfter,
        createdAt: now,
      );
}
