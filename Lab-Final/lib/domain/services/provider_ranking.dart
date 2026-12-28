import 'package:flutter/foundation.dart';

import '../../core/constants/service_categories.dart';
import '../entities/entities.dart';
import 'business_rules.dart';

/// Transparent, rule-based provider ranking for the AI Smart Service Finder.
///
/// This is NOT machine learning. The ML classifier only predicts the service
/// category; this ranking then orders eligible providers in that category
/// with fixed, documented points (total 100):
///
/// | Factor        | Points | Rule                                                    |
/// |---------------|--------|---------------------------------------------------------|
/// | Availability  | 25     | 25 if the provider is online now, else 0                |
/// | Service area  | 25     | 25 if the customer's area is one of the provider's      |
/// |               |        | service areas; 15 if within the provider's radius; 0   |
/// | Rating        | 30     | rating / 5 x 30; with no reviews yet the rating is not  |
/// |               |        | evidence, so a neutral 15 (half) is given               |
/// | Experience    | 20     | min(years, 10) / 10 x 20                                |
///
/// Hard filters (a provider is not listed at all if any fails): same category,
/// category not paused by Admin, provider account active and verified
/// ([BookingRules.canProviderReceiveRequests]).
/// Ties are broken by shorter distance, then name.
abstract final class ProviderRanking {
  static const double availabilityMax = 25;
  static const double serviceAreaMax = 25;
  static const double serviceAreaRadiusPoints = 15;
  static const double ratingMax = 30;
  static const double noReviewsRatingPoints = 15;
  static const double experienceMax = 20;
  static const int experienceCapYears = 10;

  static List<RankedProvider> rank({
    required ServiceCategoryId category,
    required List<ProviderProfile> profiles,
    required List<AppUser> users,
    required List<ServiceCategoryEntity> categories,
    String? customerArea,
  }) {
    final categoryActive =
        categories.where((c) => c.id == category).firstOrNull?.active ?? true;
    if (!categoryActive) return const [];

    final usersById = {for (final u in users) u.id: u};
    final area = customerArea?.trim().toLowerCase() ?? '';
    final ranked = <RankedProvider>[];

    for (final p in profiles) {
      if (p.categoryId != category) continue;
      final user = usersById[p.userId];
      if (user == null || !BookingRules.canProviderReceiveRequests(user, p)) continue;

      final availability = p.isOnline ? availabilityMax : 0.0;

      final inArea = area.isNotEmpty &&
          (p.primaryArea.toLowerCase() == area ||
              p.serviceAreas.any((a) => a.toLowerCase() == area));
      final withinRadius = p.distanceKm <= p.serviceRadiusKm;
      final serviceArea = inArea
          ? serviceAreaMax
          : withinRadius
              ? serviceAreaRadiusPoints
              : 0.0;

      final hasReviews = p.reviewCount > 0;
      final rating = hasReviews
          ? (p.ratingAggregate.clamp(0, 5) / 5) * ratingMax
          : noReviewsRatingPoints;
      final years = p.experienceYears.clamp(0, experienceCapYears);
      final experience = years / experienceCapYears * experienceMax;

      ranked.add(RankedProvider(
        profile: p,
        user: user,
        factors: [
          RankingFactor(
            label: 'Availability',
            points: availability,
            maxPoints: availabilityMax,
            detail: p.isOnline ? 'Online now' : 'Offline at the moment',
          ),
          RankingFactor(
            label: 'Service area',
            points: serviceArea,
            maxPoints: serviceAreaMax,
            detail: inArea
                ? 'Serves $customerArea'
                : withinRadius
                    ? '${p.distanceKm.toStringAsFixed(1)} km, within ${p.serviceRadiusKm.toStringAsFixed(0)} km radius'
                    : '${p.distanceKm.toStringAsFixed(1)} km, outside service radius',
          ),
          RankingFactor(
            label: 'Rating',
            points: rating,
            maxPoints: ratingMax,
            detail: hasReviews
                ? '${p.ratingAggregate.toStringAsFixed(1)} / 5 from ${p.reviewCount} review${p.reviewCount == 1 ? '' : 's'}'
                : 'No reviews yet (neutral points)',
          ),
          RankingFactor(
            label: 'Experience',
            points: experience,
            maxPoints: experienceMax,
            detail: '${p.experienceYears} years (capped at $experienceCapYears)',
          ),
        ],
      ));
    }

    ranked.sort((a, b) {
      final byScore = b.totalScore.compareTo(a.totalScore);
      if (byScore != 0) return byScore;
      final byDistance = a.profile.distanceKm.compareTo(b.profile.distanceKm);
      if (byDistance != 0) return byDistance;
      return a.profile.displayName.compareTo(b.profile.displayName);
    });
    return ranked;
  }
}

@immutable
class RankingFactor {
  const RankingFactor({
    required this.label,
    required this.points,
    required this.maxPoints,
    required this.detail,
  });

  final String label;
  final double points;
  final double maxPoints;
  final String detail;
}

@immutable
class RankedProvider {
  const RankedProvider({required this.profile, required this.user, required this.factors});

  final ProviderProfile profile;
  final AppUser user;
  final List<RankingFactor> factors;

  double get totalScore => factors.fold(0, (sum, f) => sum + f.points);
}
