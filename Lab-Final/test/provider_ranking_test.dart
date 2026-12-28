import 'package:fix_mate/core/constants/service_categories.dart';
import 'package:fix_mate/data/demo/demo_seed_data.dart';
import 'package:fix_mate/domain/enums/domain_enums.dart';
import 'package:fix_mate/domain/services/provider_ranking.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final state = DemoSeedData.createInitialState();

  List<RankedProvider> rank(
    ServiceCategoryId cat, {
    String? area = 'Johar Town',
    List<dynamic>? users,
    List<dynamic>? categories,
    List<dynamic>? profiles,
  }) {
    return ProviderRanking.rank(
      category: cat,
      profiles: profiles?.cast() ?? state.providerProfiles,
      users: users?.cast() ?? state.users,
      categories: categories?.cast() ?? state.categories,
      customerArea: area,
    );
  }

  test('only providers of the chosen category are ranked', () {
    for (final cat in ServiceCategoryId.values) {
      final ranked = rank(cat);
      expect(ranked, isNotEmpty, reason: cat.name);
      expect(ranked.every((r) => r.profile.categoryId == cat), isTrue);
    }
  });

  test('score is the documented sum of four factors with max 100', () {
    final max = ProviderRanking.availabilityMax +
        ProviderRanking.serviceAreaMax +
        ProviderRanking.ratingMax +
        ProviderRanking.experienceMax;
    expect(max, 100);
    for (final r in rank(ServiceCategoryId.electrician)) {
      expect(r.factors.map((f) => f.label), ['Availability', 'Service area', 'Rating', 'Experience']);
      expect(r.totalScore, closeTo(r.factors.fold<double>(0, (s, f) => s + f.points), 1e-9));
      for (final f in r.factors) {
        expect(f.points, inInclusiveRange(0, f.maxPoints));
      }
    }
  });

  test('electricians: online provider in area ranks above offline provider', () {
    final ranked = rank(ServiceCategoryId.electrician);
    expect(ranked.first.profile.displayName, 'Ali Electrician');
    expect(ranked.first.totalScore, closeTo(25 + 25 + 4.9 / 5 * 30 + 8 / 10 * 20, 1e-9));
    final zahid = ranked.firstWhere((r) => r.profile.displayName == 'Zahid Electricals');
    expect(zahid.factors.first.points, 0, reason: 'offline gets no availability points');
    expect(zahid.factors.last.points, 20, reason: 'experience is capped at 10 years');
  });

  test('service area: serving the customer area gives 25, only within radius gives 15', () {
    final ranked = rank(ServiceCategoryId.acTechnician);
    final bilal = ranked.firstWhere((r) => r.profile.displayName == 'Bilal CoolCare');
    final imran = ranked.firstWhere((r) => r.profile.displayName == 'Imran AC Tech');
    expect(bilal.factors[1].points, 25, reason: 'Bilal lists Johar Town');
    expect(imran.factors[1].points, 15, reason: 'Imran is 4 km away, radius 15 km');
  });

  test('a rating with no reviews gets neutral half points, not full credit', () {
    // Demo data: Bilal has a 4.8 rating but 0 reviews.
    final ranked = rank(ServiceCategoryId.acTechnician);
    expect(ranked.map((r) => r.profile.displayName).toList(), ['Imran AC Tech', 'Bilal CoolCare']);
    final bilal = ranked.last;
    expect(bilal.factors[2].points, ProviderRanking.noReviewsRatingPoints);
    expect(bilal.factors[2].detail, 'No reviews yet (neutral points)');

    // Once Bilal has reviews, his area advantage puts him first.
    final profiles = [
      for (final p in state.providerProfiles)
        p.displayName == 'Bilal CoolCare' ? p.copyWith(reviewCount: 3) : p,
    ];
    final reRanked = rank(ServiceCategoryId.acTechnician, profiles: profiles);
    expect(reRanked.first.profile.displayName, 'Bilal CoolCare');
    expect(reRanked.first.factors[2].points, closeTo(4.8 / 5 * 30, 1e-9));
  });

  test('without a known customer area the radius rule is used', () {
    final ranked = rank(ServiceCategoryId.electrician, area: null);
    expect(ranked.first.factors[1].points, ProviderRanking.serviceAreaRadiusPoints);
  });

  test('suspended providers are excluded', () {
    final ali = state.providerProfiles.firstWhere((p) => p.displayName == 'Ali Electrician');
    final users = [
      for (final u in state.users)
        u.id == ali.userId ? u.copyWith(accountStatus: AccountStatus.suspended) : u,
    ];
    final ranked = rank(ServiceCategoryId.electrician, users: users);
    expect(ranked.any((r) => r.profile.userId == ali.userId), isFalse);
  });

  test('a category paused by Admin returns no providers', () {
    final categories = [
      for (final c in state.categories)
        c.id == ServiceCategoryId.plumber ? c.copyWith(active: false) : c,
    ];
    expect(rank(ServiceCategoryId.plumber, categories: categories), isEmpty);
  });
}
