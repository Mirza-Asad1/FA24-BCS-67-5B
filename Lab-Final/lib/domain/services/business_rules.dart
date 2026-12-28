import '../../core/config/app_environment.dart';
import '../entities/entities.dart';
import '../enums/domain_enums.dart';

/// Scheduling conflict, availability, advance-window, and travel estimator
/// enforcing Implementation Brief §5 & §13.
abstract final class SchedulingEngine {
  /// Ensures requested booking date lies inside both the Admin system maximum
  /// and the provider's chosen advance booking window.
  static String? validateAdvanceWindow({
    required DateTime preferredStart,
    required DateTime now,
    required int providerMaxDays,
    required int systemMaxDays,
  }) {
    if (preferredStart.isBefore(now.add(const Duration(minutes: 30)))) {
      return 'Please pick a date and time at least 30 minutes from now.';
    }
    final allowedDays = providerMaxDays.clamp(1, systemMaxDays);
    final maxDate = now.add(Duration(days: allowedDays));
    if (preferredStart.isAfter(maxDate)) {
      return 'This provider accepts bookings up to $allowedDays days in advance.';
    }
    return null;
  }

  /// Checks weekly working hours and unavailable date exceptions.
  static String? validateProviderAvailability({
    required DateTime preferredStart,
    required int durationMinutes,
    required AvailabilityRules rules,
  }) {
    final isoDate =
        '${preferredStart.year.toString().padLeft(4, '0')}-${preferredStart.month.toString().padLeft(2, '0')}-${preferredStart.day.toString().padLeft(2, '0')}';
    if (rules.unavailableDatesIso.contains(isoDate)) {
      return 'Provider is marked unavailable on $isoDate.';
    }

    final dayRule = rules.weeklySchedule.firstWhere(
      (r) => r.weekday == preferredStart.weekday,
      orElse: () => DailyScheduleRule(
        weekday: preferredStart.weekday,
        enabled: false,
        startMinutes: 540,
        endMinutes: 1080,
      ),
    );
    if (!dayRule.enabled) {
      return 'Provider does not work on ${_weekdayName(preferredStart.weekday)}.';
    }

    final startMin = preferredStart.hour * 60 + preferredStart.minute;
    final endMin = startMin + durationMinutes;
    if (startMin < dayRule.startMinutes || endMin > dayRule.endMinutes) {
      return 'Selected slot falls outside working hours (${dayRule.formattedWindow}).';
    }
    return null;
  }

  /// Detects overlaps with any confirmed/arrived/in-progress booking after
  /// adding duration, buffer, travel time, and minimum gap.
  static Booking? findConflictingBooking({
    required DateTime preferredStart,
    required int durationMinutes,
    required List<Booking> existingProviderBookings,
    required AvailabilityRules rules,
    String? excludeBookingId,
  }) {
    final gapMinutes = rules.bufferMinutes > rules.minimumGapMinutes
        ? rules.bufferMinutes
        : rules.minimumGapMinutes;
    final padding = Duration(minutes: gapMinutes + rules.travelTimeMinutes);

    final candStart = preferredStart;
    final candEnd = preferredStart.add(Duration(minutes: durationMinutes));

    for (final b in existingProviderBookings) {
      if (excludeBookingId != null && b.id == excludeBookingId) continue;
      if (!b.status.occupiesSchedule) continue;

      final bStart = b.preferredStart.subtract(padding);
      final bEnd = b.preferredStart
          .add(Duration(minutes: b.durationEstimateMinutes))
          .add(padding);

      final overlaps = candStart.isBefore(bEnd) && candEnd.isAfter(bStart);
      if (overlaps) return b;
    }
    return null;
  }

  static int calculateTravelEstimatePkr({
    required double distanceKm,
    required int ratePerKmPkr,
  }) {
    if (ratePerKmPkr <= 0 || distanceKm <= 0) return 0;
    return (distanceKm * ratePerKmPkr).round();
  }

  static String _weekdayName(int weekday) => switch (weekday) {
    1 => 'Monday',
    2 => 'Tuesday',
    3 => 'Wednesday',
    4 => 'Thursday',
    5 => 'Friday',
    6 => 'Saturday',
    _ => 'Sunday',
  };
}

class CancellationEvaluation {
  const CancellationEvaluation({
    required this.allowed,
    required this.isLate,
    required this.estimatedFeePkr,
    required this.message,
  });

  final bool allowed;
  final bool isLate;
  final int estimatedFeePkr;
  final String message;
}

/// Centralized business rules reflecting the FixMate Implementation Brief (§13).
abstract final class BookingRules {
  static bool canProviderReceiveRequests(
    AppUser user,
    ProviderProfile profile,
  ) {
    return user.role == UserRole.provider &&
        user.accountStatus == AccountStatus.active &&
        user.emailVerified;
  }

  static bool isExpired(Booking booking, DateTime now) {
    return booking.status == BookingStatus.pendingProviderResponse &&
        !now.isBefore(booking.expiresAt);
  }

  static bool canViewBooking({
    required String viewerId,
    required UserRole viewerRole,
    required Booking booking,
  }) {
    return switch (viewerRole) {
      UserRole.customer => booking.customerId == viewerId,
      UserRole.provider => booking.providerId == viewerId,
      UserRole.admin => true,
    };
  }

  /// Provider phone numbers are revealed strictly AFTER a customer has
  /// submitted a booking request for that provider (Brief §6, §10, §14).
  static bool canRevealProviderPhone({
    required String viewerId,
    required UserRole viewerRole,
    required String providerId,
    required List<Booking> allBookings,
  }) {
    if (viewerRole == UserRole.admin) return true;
    if (viewerId == providerId) return true;
    return allBookings.any(
      (b) => b.customerId == viewerId && b.providerId == providerId,
    );
  }

  static CancellationEvaluation evaluateCancellation({
    required Booking booking,
    required DateTime now,
    required ConfigurablePolicy policy,
  }) {
    if (booking.status.isTerminal) {
      return const CancellationEvaluation(
        allowed: false,
        isLate: false,
        estimatedFeePkr: 0,
        message: 'Completed, expired, rejected, or cancelled bookings cannot be cancelled.',
      );
    }

    if (booking.status == BookingStatus.inProgress) {
      return const CancellationEvaluation(
        allowed: false,
        isLate: true,
        estimatedFeePkr: 0,
        message: 'Service is already in progress. Please file a complaint or contact support if there is an issue.',
      );
    }

    final cutoff = booking.preferredStart.subtract(
      Duration(hours: policy.cancellationCutoffHours),
    );
    final isLate =
        booking.status == BookingStatus.confirmed && now.isAfter(cutoff);
    if (isLate) {
      final fee = policy.cancellationFeePkr;
      return CancellationEvaluation(
        allowed: true,
        isLate: true,
        estimatedFeePkr: fee,
        message: fee > 0
            ? 'Within configurable ${policy.cancellationCutoffHours}h cut-off window. Late cancellation fee policy: Rs. $fee.'
            : 'Within configurable ${policy.cancellationCutoffHours}h cut-off window. No fee is currently configured.',
      );
    }

    return const CancellationEvaluation(
      allowed: true,
      isLate: false,
      estimatedFeePkr: 0,
      message: 'Free cancellation applies outside the cut-off window.',
    );
  }

  static bool canSubmitReview({
    required Booking booking,
    required String actorId,
    required List<ReviewRecord> existingReviews,
  }) {
    if (booking.customerId != actorId) return false;
    if (booking.status != BookingStatus.completed) return false;
    return !existingReviews.any((r) => r.bookingId == booking.id);
  }

  static bool canEditReview({
    required ReviewRecord review,
    required String actorId,
    required DateTime now,
    required ConfigurablePolicy policy,
  }) {
    if (review.customerId != actorId) return false;
    final editDeadline = review.createdAt.add(
      Duration(hours: policy.reviewEditWindowHours),
    );
    return now.isBefore(editDeadline);
  }

  static String? validateDiscount({
    required DiscountType type,
    required int value,
    required DateTime startAt,
    required DateTime endAt,
  }) {
    if (value <= 0) return 'Discount value must be greater than zero.';
    if (type == DiscountType.percentage && value > 80) {
      return 'Percentage discount cannot exceed 80%.';
    }
    if (!endAt.isAfter(startAt)) {
      return 'End date must be after start date.';
    }
    return null;
  }

  static (double avg, int count) recalculateRating(
    List<ReviewRecord> providerReviews,
  ) {
    final visible = providerReviews
        .where((r) => r.moderationStatus != ModerationStatus.removed)
        .toList();
    if (visible.isEmpty) return (0.0, 0);
    final sum = visible.fold<int>(0, (acc, r) => acc + r.rating);
    return (
      double.parse((sum / visible.length).toStringAsFixed(1)),
      visible.length,
    );
  }
}
