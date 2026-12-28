import '../../core/config/app_environment.dart';
import '../../core/constants/service_categories.dart';
import '../../core/utils/pk_phone.dart';
import '../../domain/entities/entities.dart';
import '../../domain/enums/domain_enums.dart';
import '../demo/demo_seed_data.dart';

/// Records created together when an account is registered.
class NewAccount {
  const NewAccount({
    required this.user,
    this.address,
    this.providerProfile,
    this.availability,
  });

  final AppUser user;
  final ServiceAddressEntity? address;
  final ProviderProfile? providerProfile;
  final AvailabilityRules? availability;
}

/// Validation and record creation shared by the local demo store and the
/// Firebase account service, so both modes register identical accounts.
abstract final class AccountBuilder {
  static String normalizeEmail(String email) => email.trim().toLowerCase();

  static String initialsOf(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'FM';
    if (parts.length == 1) {
      final only = parts.first;
      return only.substring(0, only.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  /// Returns an error message, or null when the details are valid.
  /// Leave [password] out for accounts that sign in with Google.
  static String? validate({
    required String fullName,
    required String email,
    required String phone,
    String? password,
    int? startingChargePkr,
    int? visitFeePkr,
  }) {
    final normalized = normalizeEmail(email);
    if (fullName.trim().length < 2) return 'Enter your full name.';
    if (!normalized.contains('@') || !normalized.contains('.')) {
      return 'Enter a valid email.';
    }
    if (phoneProblem(phone) case final problem?) return problem;
    if (password != null && password.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    if ((startingChargePkr != null && startingChargePkr <= 0) ||
        (visitFeePkr != null && visitFeePkr < 0)) {
      return 'Starting charge must be greater than Rs. 0.';
    }
    return null;
  }

  static NewAccount customer({
    required String id,
    required String addressId,
    required String fullName,
    required String email,
    required String phone,
    required String city,
    required String address,
    required DateTime now,
  }) {
    return NewAccount(
      user: _user(
        id: id,
        role: UserRole.customer,
        fullName: fullName,
        email: email,
        phone: phone,
        city: city,
        address: address,
        now: now,
      ),
      address: ServiceAddressEntity(
        id: addressId,
        ownerId: id,
        label: 'Home',
        area: city.trim(),
        city: city.trim(),
        formattedAddress: address.trim(),
        isDefault: true,
      ),
    );
  }

  static NewAccount provider({
    required String id,
    required String fullName,
    required String email,
    required String phone,
    required String city,
    required String address,
    required ServiceCategoryId categoryId,
    required List<String> skills,
    required int experienceYears,
    required String description,
    required int startingChargePkr,
    required int visitFeePkr,
    required ConfigurablePolicy policy,
    required DateTime now,
  }) {
    return NewAccount(
      user: _user(
        id: id,
        role: UserRole.provider,
        fullName: fullName,
        email: email,
        phone: phone,
        city: city,
        address: address,
        now: now,
      ),
      providerProfile: ProviderProfile(
        userId: id,
        displayName: fullName.trim(),
        categoryId: categoryId,
        skills: skills.isEmpty ? ['General Repair'] : skills,
        experienceYears: experienceYears.clamp(0, 50),
        description: description.trim(),
        startingChargePkr: startingChargePkr,
        visitFeePkr: visitFeePkr,
        additionalWorkNote:
            'Additional materials and labor require customer approval inside FixMate.',
        city: city.trim(),
        primaryArea: city.trim(),
        serviceAreas: [city.trim()],
        serviceRadiusKm: 10,
        travelChargePerKmPkr: 50,
        ratingAggregate: 0,
        reviewCount: 0,
        completedJobsCount: 0,
        distanceKm: 1.8,
        isOnline: true,
        maxAdvanceBookingDays: 14,
        avgServiceDurationMinutes: 90,
        initials: initialsOf(fullName),
        avatarStartHex: 0xFF0A6F55,
        avatarEndHex: 0xFF153F3B,
      ),
      availability: AvailabilityRules(
        providerId: id,
        weeklySchedule: DemoSeedData.defaultWeeklySchedule(),
        bufferMinutes: policy.defaultServiceBufferMinutes,
        minimumGapMinutes: policy.defaultMinimumGapMinutes,
      ),
    );
  }

  static AppUser _user({
    required String id,
    required UserRole role,
    required String fullName,
    required String email,
    required String phone,
    required String city,
    required String address,
    required DateTime now,
  }) {
    return AppUser(
      id: id,
      role: role,
      fullName: fullName.trim(),
      email: normalizeEmail(email),
      phone: phone.trim(),
      emailVerified: false,
      phoneVerified: false,
      accountStatus: AccountStatus.pendingVerification,
      city: city.trim(),
      address: address.trim(),
      initials: initialsOf(fullName),
      createdAt: now,
      updatedAt: now,
    );
  }
}
