import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/services/business_rules.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';
import '../../../../shared/current_location_button.dart';

/// Booking Request Form matching reference screen 5 (PDF Page 2).
/// Validates advance booking window, weekly hours, and booking overlap
/// conflicts (duration + buffer + travel) inside the authoritative store.
class BookingRequestScreen extends ConsumerStatefulWidget {
  const BookingRequestScreen({
    super.key,
    required this.providerId,
    this.rebookDescription,
    this.rebookNotes,
  });

  final String providerId;
  final String? rebookDescription;
  final String? rebookNotes;

  @override
  ConsumerState<BookingRequestScreen> createState() =>
      _BookingRequestScreenState();
}

class _BookingRequestScreenState extends ConsumerState<BookingRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descCtrl;
  late final TextEditingController _notesCtrl;
  final _instructionsCtrl = TextEditingController();
  final _manualAddressCtrl = TextEditingController();
  final _photoNoteCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 11, minute: 0);
  String? _selectedAddressId;
  bool _urgent = false;
  bool _useManualAddress = false;
  final List<String> _photoNotes = [];
  String? _submitError;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.rebookDescription ?? '');
    _notesCtrl = TextEditingController(text: widget.rebookNotes ?? '');
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _notesCtrl.dispose();
    _instructionsCtrl.dispose();
    _manualAddressCtrl.dispose();
    _photoNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(int maxDays) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: now,
      lastDate: now.add(Duration(days: maxDays)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) setState(() => _selectedTime = picked);
  }

  Future<void> _submit() async {
    if (_sending) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitError = null);

    final platform = ref.read(fixMateStoreProvider);
    final user = platform.activeUser;
    final profile = platform.providerProfiles
        .where((p) => p.userId == widget.providerId)
        .firstOrNull;
    if (user == null || profile == null) return;

    final userAddresses =
        platform.addresses.where((a) => a.ownerId == user.id).toList();
    String addressText = _manualAddressCtrl.text.trim();
    String areaLabel = profile.city;
    // Without saved addresses the text field is shown, so use what was typed.
    if (!_useManualAddress &&
        (userAddresses.isNotEmpty || addressText.isEmpty)) {
      final chosen = userAddresses
              .where((a) => a.id == _selectedAddressId)
              .firstOrNull ??
          userAddresses.firstOrNull;
      if (chosen != null) {
        addressText = chosen.formattedAddress;
        areaLabel = chosen.shortLocation;
      } else {
        addressText = user.address;
        areaLabel = user.city;
      }
    }

    final preferredStart = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    final res = ref.read(fixMateStoreProvider.notifier).createBookingRequest(
          customerId: user.id,
          providerId: profile.userId,
          categoryId: profile.categoryId,
          description: _descCtrl.text,
          addressSnapshot: addressText,
          areaLabel: areaLabel,
          preferredStart: preferredStart,
          photoNotes: _photoNotes,
          notes: _notesCtrl.text,
          specialInstructions: _instructionsCtrl.text,
          urgent: _urgent,
        );

    if (res.isError) {
      setState(() => _submitError = res.failure!.message);
      return;
    }

    // Online, only say "sent" once the server has the request.
    _sending = true;
    final saved = await ref
        .read(fixMateStoreProvider.notifier)
        .lastSave
        .then<bool?>((ok) => ok)
        .timeout(const Duration(seconds: 15), onTimeout: () => null);
    if (!mounted) return;
    _sending = false;
    if (saved == false) {
      setState(
        () => _submitError = 'Your request was not sent. Please try again.',
      );
      return;
    }

    final created = res.value!;
    showFixMateSnack(
      context,
      saved == null
          ? 'No connection. Your request will be sent when you are online.'
          : 'Request #${created.bookingCode} sent! Provider contact is now unlocked.',
    );
    context.go('/customer/booking/${created.id}');
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final user = platform.activeUser;
    final profile = platform.providerProfiles
        .where((p) => p.userId == widget.providerId)
        .firstOrNull;
    if (user == null || profile == null) {
      return Scaffold(
        appBar: const FixMateAppBar(title: Text('Book Service')),
        body: const Center(
          child: FixMateErrorState(
            title: 'Booking Unavailable',
            message: 'Sign in as a customer and choose an active provider.',
          ),
        ),
      );
    }

    final colors = context.fmColors;
    final category = FixMateCategories.byId(profile.categoryId);
    final maxAllowedDays = profile.maxAdvanceBookingDays
        .clamp(1, platform.policy.maxAdvanceBookingDays);
    final userAddresses =
        platform.addresses.where((a) => a.ownerId == user.id).toList();
    final travelEstimate = SchedulingEngine.calculateTravelEstimatePkr(
      distanceKm: profile.distanceKm,
      ratePerKmPkr: profile.travelChargePerKmPkr,
    );

    return Scaffold(
      appBar: const FixMateAppBar(
        glass: true,
        title: Text('Book Service'),
      ),
      body: FixMateAmbientBackdrop(
        child: FixMateResponsiveContainer(
          maxWidth: 680,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                FixMateSpacing.lg,
                FixMateSpacing.md,
                FixMateSpacing.lg,
                FixMateSpacing.xxl,
              ),
              children: [
                FixMateCard(
                  child: Row(
                    children: [
                      FixMateAvatar(
                        initials: profile.initials,
                        size: 50,
                        startColor: Color(profile.avatarStartHex),
                        endColor: Color(profile.avatarEndHex),
                      ),
                      const SizedBox(width: FixMateSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${category.label} Service',
                              style: context.textTheme.titleMedium,
                            ),
                            Text(
                              'with ${profile.displayName} • Up to $maxAllowedDays days ahead',
                              style: context.textTheme.bodySmall,
                            ),
                          ],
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
                      Text('Preferred Date & Time', style: context.textTheme.titleSmall),
                      const SizedBox(height: FixMateSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: FixMateButton(
                              label: formatDateShort(_selectedDate),
                              icon: Icons.calendar_today_outlined,
                              variant: FixMateButtonVariant.secondary,
                              size: FixMateButtonSize.sm,
                              onPressed: () => _pickDate(maxAllowedDays),
                            ),
                          ),
                          const SizedBox(width: FixMateSpacing.sm),
                          Expanded(
                            child: FixMateButton(
                              label: _selectedTime.format(context),
                              icon: Icons.schedule_rounded,
                              variant: FixMateButtonVariant.secondary,
                              size: FixMateButtonSize.sm,
                              onPressed: _pickTime,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: FixMateSpacing.xs + 2),
                      Text(
                        'Conflicts are checked automatically against duration (${profile.avgServiceDurationMinutes}m), buffer, travel time, and weekly schedule.',
                        style: context.textTheme.labelSmall,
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
                              'Service Address',
                              style: context.textTheme.titleSmall,
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(
                              () => _useManualAddress = !_useManualAddress,
                            ),
                            child: Text(
                              _useManualAddress ? 'Use Saved' : 'Enter Manually',
                            ),
                          ),
                        ],
                      ),
                      if (_useManualAddress || userAddresses.isEmpty)
                        FixMateTextField(
                          hintText: 'House, Street, Area/Sector, City',
                          controller: _manualAddressCtrl,
                          prefixIcon: Icons.location_on_outlined,
                          validator: (v) {
                            if (_useManualAddress &&
                                (v == null || v.trim().length < 6)) {
                              return 'Enter complete street address.';
                            }
                            return null;
                          },
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: userAddresses.map((addr) {
                            final activeId =
                                _selectedAddressId ?? userAddresses.first.id;
                            return FixMateFilterChip(
                              label: '${addr.label} (${addr.area})',
                              icon: Icons.location_on_outlined,
                              selected: addr.id == activeId,
                              onTap: () =>
                                  setState(() => _selectedAddressId = addr.id),
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: FixMateSpacing.xs + 2),
                      CurrentLocationButton(
                        onFound: (place) => setState(() {
                          _useManualAddress = true;
                          _manualAddressCtrl.text = place.address;
                        }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: FixMateSpacing.md),
                FixMateCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FixMateTextField(
                        label: 'Describe the Problem',
                        hintText: 'e.g. Main breaker trips when AC starts, two sockets dead',
                        controller: _descCtrl,
                        maxLines: 4,
                        maxLength: 500,
                        validator: (v) => v == null || v.trim().length < 10
                            ? 'Describe the issue in at least 10 characters.'
                            : null,
                      ),
                      const SizedBox(height: FixMateSpacing.md),
                      FixMateTextField(
                        label: 'Additional Notes (Optional)',
                        hintText: 'e.g. Bring replacement switch / spare cable',
                        controller: _notesCtrl,
                        maxLines: 2,
                      ),
                      const SizedBox(height: FixMateSpacing.md),
                      FixMateTextField(
                        label: 'Special Visit Instructions (Optional)',
                        hintText: 'e.g. Ring bell twice / call at gate',
                        controller: _instructionsCtrl,
                      ),
                      const SizedBox(height: FixMateSpacing.md),
                      Text(
                        'Problem Photos (Optional — note reference in local demo)',
                        style: context.textTheme.labelMedium,
                      ),
                      const SizedBox(height: FixMateSpacing.xs + 2),
                      Row(
                        children: [
                          Expanded(
                            child: FixMateTextField(
                              hintText: 'e.g. burnt-socket-photo.jpg',
                              controller: _photoNoteCtrl,
                            ),
                          ),
                          const SizedBox(width: 8),
                          FixMateButton(
                            label: 'Add',
                            size: FixMateButtonSize.sm,
                            variant: FixMateButtonVariant.secondary,
                            icon: Icons.add_a_photo_outlined,
                            onPressed: () {
                              final txt = _photoNoteCtrl.text.trim();
                              if (txt.isEmpty) return;
                              setState(() {
                                _photoNotes.add(txt);
                                _photoNoteCtrl.clear();
                              });
                            },
                          ),
                        ],
                      ),
                      if (_photoNotes.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _photoNotes
                              .map(
                                (p) => Chip(
                                  label: Text(p),
                                  onDeleted: () =>
                                      setState(() => _photoNotes.remove(p)),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: FixMateSpacing.md),
                FixMateCard(
                  child: Column(
                    children: [
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Row(
                          children: [
                            Icon(Icons.priority_high_rounded, color: colors.warning),
                            const SizedBox(width: 6),
                            const Text('Urgent Priority Request'),
                          ],
                        ),
                        subtitle: const Text(
                          'Flags request as urgent — does not guarantee immediate service.',
                        ),
                        value: _urgent,
                        onChanged: (v) => setState(() => _urgent = v),
                      ),
                      if (_urgent) ...[
                        const SizedBox(height: FixMateSpacing.sm),
                        const FixMateDisclaimerBanner(
                          icon: Icons.emergency_outlined,
                          title: 'Not an Emergency Service',
                          message:
                              'For immediate danger (fire, gas leak, or serious electrical hazard), contact local emergency services immediately.',
                          tone: FixMateBannerTone.warning,
                        ),
                      ],
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Estimated Travel Charge',
                            style: context.textTheme.bodySmall,
                          ),
                          Text(
                            '${formatPkr(travelEstimate)} (estimate)',
                            style: context.textTheme.titleSmall?.copyWith(
                              color: colors.accentDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Travel charge is an estimate only and enters the final price strictly after your explicit in-app approval. Pending requests expire after 24 hours.',
                        style: context.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
                if (_submitError != null) ...[
                  const SizedBox(height: FixMateSpacing.md),
                  FixMateDisclaimerBanner(
                    icon: Icons.event_busy_rounded,
                    title: 'Schedule / Validation Issue',
                    message: _submitError!,
                    tone: FixMateBannerTone.error,
                  ),
                ],
                const SizedBox(height: FixMateSpacing.xl),
                FixMateButton(
                  label: 'Send Request',
                  size: FixMateButtonSize.lg,
                  icon: Icons.send_rounded,
                  expanded: true,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
