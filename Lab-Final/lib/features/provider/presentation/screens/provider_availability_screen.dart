import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/demo/demo_seed_data.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/entities/entities.dart';
import '../../../../shared/ui_helpers.dart';

/// Weekly Availability & Service Areas screen matching reference Provider screen 4.
class ProviderAvailabilityScreen extends ConsumerStatefulWidget {
  const ProviderAvailabilityScreen({super.key});

  @override
  ConsumerState<ProviderAvailabilityScreen> createState() =>
      _ProviderAvailabilityScreenState();
}

class _ProviderAvailabilityScreenState
    extends ConsumerState<ProviderAvailabilityScreen> {
  int _tab = 0; // 0: Weekly Availability, 1: Service Areas
  final _areaCtrl = TextEditingController();
  final _exceptionDateCtrl = TextEditingController();

  @override
  void dispose() {
    _areaCtrl.dispose();
    _exceptionDateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final user = platform.activeUser;
    if (user == null) return const SizedBox.shrink();

    final profile = platform.providerProfiles
        .where((p) => p.userId == user.id)
        .firstOrNull;
    if (profile == null) return const SizedBox.shrink();

    final rules = platform.availabilityRules
        .where((r) => r.providerId == user.id)
        .firstOrNull ??
        AvailabilityRules(
          providerId: user.id,
          weeklySchedule: DemoSeedData.defaultWeeklySchedule(),
        );

    final systemMax = platform.policy.maxAdvanceBookingDays;
    final colors = context.fmColors;

    return Scaffold(
      appBar: const FixMateAppBar(
        glass: true,
        title: Text('Availability & Areas'),
      ),
      body: FixMateAmbientBackdrop(
        child: FixMateResponsiveContainer(
          maxWidth: 680,
          child: ListView(
            padding: const EdgeInsets.all(FixMateSpacing.lg),
            children: [
              Wrap(
                spacing: 8,
                children: [
                  FixMateFilterChip(
                    label: 'Weekly Availability',
                    selected: _tab == 0,
                    onTap: () => setState(() => _tab = 0),
                  ),
                  FixMateFilterChip(
                    label: 'Service Areas',
                    selected: _tab == 1,
                    onTap: () => setState(() => _tab = 1),
                  ),
                ],
              ),
              const SizedBox(height: FixMateSpacing.lg),
              if (_tab == 0) ...[
                FixMateCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Set Your Weekly Hours',
                        style: context.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Practical weekly hours with buffer, travel, and minimum-gap protection.',
                        style: context.textTheme.bodySmall,
                      ),
                      const SizedBox(height: FixMateSpacing.md),
                      ...rules.weeklySchedule.map((day) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 42,
                                child: Text(
                                  day.dayShortName,
                                  style: context.textTheme.titleSmall,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  day.formattedWindow,
                                  style: context.textTheme.bodySmall?.copyWith(
                                    color: day.enabled
                                        ? colors.textPrimary
                                        : colors.textMuted,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: day.enabled,
                                onChanged: (enabled) {
                                  final nextWeek = rules.weeklySchedule
                                      .map(
                                        (d) => d.weekday == day.weekday
                                            ? d.copyWith(enabled: enabled)
                                            : d,
                                      )
                                      .toList();
                                  store.updateAvailabilityRules(
                                    rules.copyWith(weeklySchedule: nextWeek),
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: FixMateSpacing.md),
                FixMateCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Buffer & Advance Window',
                        style: context.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Buffer between jobs: ${rules.bufferMinutes} mins',
                        style: context.textTheme.bodySmall,
                      ),
                      Slider(
                        value: rules.bufferMinutes.toDouble(),
                        min: 15,
                        max: 90,
                        divisions: 5,
                        onChanged: (v) => store.updateAvailabilityRules(
                          rules.copyWith(bufferMinutes: v.round()),
                        ),
                      ),
                      Text(
                        'Minimum gap: ${rules.minimumGapMinutes} mins • Travel estimate: ${rules.travelTimeMinutes} mins',
                        style: context.textTheme.bodySmall,
                      ),
                      const Divider(height: 24),
                      Text(
                        'Advance Booking Window: ${profile.maxAdvanceBookingDays} days (Admin max: $systemMax)',
                        style: context.textTheme.titleSmall,
                      ),
                      Slider(
                        value: profile.maxAdvanceBookingDays
                            .clamp(1, systemMax)
                            .toDouble(),
                        min: 1,
                        max: systemMax.toDouble(),
                        onChanged: (v) => store.updateServiceAreas(
                          providerId: user.id,
                          serviceAreas: profile.serviceAreas,
                          radiusKm: profile.serviceRadiusKm,
                          travelChargePerKmPkr: profile.travelChargePerKmPkr,
                          maxAdvanceBookingDays: v.round(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: FixMateSpacing.md),
                FixMateCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Unavailable Date Exceptions',
                        style: context.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FixMateTextField(
                              hintText: 'YYYY-MM-DD (e.g. 2026-12-25)',
                              controller: _exceptionDateCtrl,
                            ),
                          ),
                          const SizedBox(width: 8),
                          FixMateButton(
                            label: 'Block',
                            size: FixMateButtonSize.sm,
                            onPressed: () {
                              final iso = _exceptionDateCtrl.text.trim();
                              if (!RegExp(r'^\d{4}-\d{2}-\d{2}$')
                                  .hasMatch(iso)) {
                                showFixMateSnack(
                                  context,
                                  'Use YYYY-MM-DD format.',
                                  isError: true,
                                );
                                return;
                              }
                              store.updateAvailabilityRules(
                                rules.copyWith(
                                  unavailableDatesIso: [
                                    ...rules.unavailableDatesIso,
                                    iso,
                                  ],
                                ),
                              );
                              _exceptionDateCtrl.clear();
                            },
                          ),
                        ],
                      ),
                      if (rules.unavailableDatesIso.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          children: rules.unavailableDatesIso
                              .map(
                                (d) => Chip(
                                  label: Text(d),
                                  onDeleted: () => store.updateAvailabilityRules(
                                    rules.copyWith(
                                      unavailableDatesIso: rules
                                          .unavailableDatesIso
                                          .where((x) => x != d)
                                          .toList(),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ] else ...[
                FixMateCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Service Radius: ${profile.serviceRadiusKm.round()} km',
                        style: context.textTheme.titleMedium,
                      ),
                      Slider(
                        value: profile.serviceRadiusKm.clamp(3, 35),
                        min: 3,
                        max: 35,
                        divisions: 32,
                        onChanged: (v) => store.updateServiceAreas(
                          providerId: user.id,
                          serviceAreas: profile.serviceAreas,
                          radiusKm: v,
                          travelChargePerKmPkr: profile.travelChargePerKmPkr,
                          maxAdvanceBookingDays: profile.maxAdvanceBookingDays,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Estimated Travel Rate: Rs. ${profile.travelChargePerKmPkr} / km',
                        style: context.textTheme.titleSmall,
                      ),
                      Slider(
                        value: profile.travelChargePerKmPkr.toDouble().clamp(0, 150),
                        min: 0,
                        max: 150,
                        divisions: 15,
                        onChanged: (v) => store.updateServiceAreas(
                          providerId: user.id,
                          serviceAreas: profile.serviceAreas,
                          radiusKm: profile.serviceRadiusKm,
                          travelChargePerKmPkr: v.round(),
                          maxAdvanceBookingDays: profile.maxAdvanceBookingDays,
                        ),
                      ),
                      const Divider(height: 24),
                      Text('Covered Areas', style: context.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: profile.serviceAreas
                            .map(
                              (area) => Chip(
                                label: Text(area),
                                onDeleted: profile.serviceAreas.length <= 1
                                    ? null
                                    : () => store.updateServiceAreas(
                                          providerId: user.id,
                                          serviceAreas: profile.serviceAreas
                                              .where((a) => a != area)
                                              .toList(),
                                          radiusKm: profile.serviceRadiusKm,
                                          travelChargePerKmPkr:
                                              profile.travelChargePerKmPkr,
                                          maxAdvanceBookingDays:
                                              profile.maxAdvanceBookingDays,
                                        ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FixMateTextField(
                              hintText: 'Add area (e.g. Bahria Town)',
                              controller: _areaCtrl,
                            ),
                          ),
                          const SizedBox(width: 8),
                          FixMateButton(
                            label: 'Add',
                            size: FixMateButtonSize.sm,
                            onPressed: () {
                              final txt = _areaCtrl.text.trim();
                              if (txt.isEmpty) return;
                              store.updateServiceAreas(
                                providerId: user.id,
                                serviceAreas: [...profile.serviceAreas, txt],
                                radiusKm: profile.serviceRadiusKm,
                                travelChargePerKmPkr:
                                    profile.travelChargePerKmPkr,
                                maxAdvanceBookingDays:
                                    profile.maxAdvanceBookingDays,
                              );
                              _areaCtrl.clear();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
