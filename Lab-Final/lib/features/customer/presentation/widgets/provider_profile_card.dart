import 'package:flutter/material.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../domain/entities/entities.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';

/// Unified Provider card used on Customer Home, Discover, and Favorites screens.
/// Strictly omits phone number before a booking request is submitted (Brief §14).
class ProviderProfileCard extends StatelessWidget {
  const ProviderProfileCard({
    super.key,
    required this.profile,
    required this.accountUser,
    required this.isFavorite,
    required this.onTap,
    required this.onToggleFavorite,
    this.activeDiscount,
  });

  final ProviderProfile profile;
  final AppUser? accountUser;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final DiscountOffer? activeDiscount;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    final category = FixMateCategories.byId(profile.categoryId);
    final isSuspended = accountUser?.accountStatus == AccountStatus.suspended;
    final contactVerified = accountUser?.isFullyVerified ?? false;
    final duration = FixMateMotion.resolve(
      context,
      FixMateMotion.fast,
      forceReduced: context.fmGlass.reducedMotion,
    );

    return FixMateCard(
      onTap: onTap,
      padding: const EdgeInsets.all(FixMateSpacing.md + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FixMateAvatar(
            initials: profile.initials,
            size: 58,
            startColor: Color(profile.avatarStartHex),
            endColor: Color(profile.avatarEndHex),
            showOnlineDot: true,
            isOnline: profile.isOnline && !isSuspended,
          ),
          const SizedBox(width: FixMateSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        profile.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      toggled: isFavorite,
                      label: isFavorite
                          ? 'Remove ${profile.displayName} from favorites'
                          : 'Save ${profile.displayName} to favorites',
                      child: InkWell(
                        onTap: onToggleFavorite,
                        customBorder: const CircleBorder(),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: AnimatedScale(
                            scale: isFavorite ? 1.12 : 1.0,
                            duration: duration,
                            curve: FixMateMotion.standardCurve,
                            child: Icon(
                              isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 20,
                              color: isFavorite
                                  ? colors.error
                                  : colors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(Icons.star_rounded, size: 15, color: colors.accent),
                    Text(
                      '${profile.ratingAggregate.toStringAsFixed(1)} (${profile.reviewCount})',
                      style: context.textTheme.labelMedium?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '• ${profile.distanceKm.toStringAsFixed(1)} km • ${profile.experienceYears} yrs • ${category.label}',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: FixMateSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FixMateStatusBadge(
                            label:
                                'From ${formatPkr(profile.startingChargePkr)}',
                            tone: FixMateBadgeTone.gold,
                            compact: true,
                          ),
                          if (contactVerified && !isSuspended)
                            const FixMateStatusBadge(
                              label: 'Verified Email',
                              tone: FixMateBadgeTone.emerald,
                              icon: Icons.verified_user_outlined,
                              compact: true,
                            ),
                          if (isSuspended)
                            const FixMateStatusBadge(
                              label: 'Unavailable',
                              tone: FixMateBadgeTone.error,
                              compact: true,
                            )
                          else if (!profile.isOnline)
                            const FixMateStatusBadge(
                              label: 'Offline',
                              tone: FixMateBadgeTone.neutral,
                              compact: true,
                            ),
                          if (activeDiscount != null)
                            FixMateStatusBadge(
                              label:
                                  activeDiscount!.type ==
                                      DiscountType.percentage
                                  ? '${activeDiscount!.value}% Off'
                                  : 'Rs. ${activeDiscount!.value} Off',
                              tone: FixMateBadgeTone.info,
                              compact: true,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: colors.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 17,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
