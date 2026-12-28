import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import '../../../../domain/services/business_rules.dart';
import '../../../../shared/formatters.dart';
import '../../../../shared/ui_helpers.dart';

/// Send Price Proposal screen matching reference Provider screen 5 (PDF Page 2).
class ProviderPriceProposalScreen extends ConsumerStatefulWidget {
  const ProviderPriceProposalScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<ProviderPriceProposalScreen> createState() =>
      _ProviderPriceProposalScreenState();
}

class _ProviderPriceProposalScreenState
    extends ConsumerState<ProviderPriceProposalScreen> {
  final _visitCtrl = TextEditingController(text: '800');
  final _laborCtrl = TextEditingController(text: '2400');
  final _travelCtrl = TextEditingController(text: '0');
  final _discountCtrl = TextEditingController(text: '0');
  final _noteCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _visitCtrl.dispose();
    _laborCtrl.dispose();
    _travelCtrl.dispose();
    _discountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  int get _total {
    final v = int.tryParse(_visitCtrl.text.trim()) ?? 0;
    final l = int.tryParse(_laborCtrl.text.trim()) ?? 0;
    final t = int.tryParse(_travelCtrl.text.trim()) ?? 0;
    final d = int.tryParse(_discountCtrl.text.trim()) ?? 0;
    return (v + l + t - d).clamp(0, 10000000);
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final store = ref.read(fixMateStoreProvider.notifier);
    final user = platform.activeUser;
    final booking = platform.bookings
        .where((b) => b.id == widget.bookingId)
        .firstOrNull;
    if (booking == null ||
        user == null ||
        user.role != UserRole.provider ||
        !BookingRules.canViewBooking(
          viewerId: user.id,
          viewerRole: user.role,
          booking: booking,
        )) {
      return Scaffold(
        appBar: const FixMateAppBar(title: Text('Send Price Proposal')),
        body: const Center(
          child: FixMateErrorState(
            title: 'Booking Not Found',
            message: 'This booking is unavailable or not accessible to this account.',
          ),
        ),
      );
    }

    final colors = context.fmColors;

    return Scaffold(
      appBar: FixMateAppBar(
        glass: true,
        title: const Text('Send Price Proposal'),
        subtitle: Text(
          '#${booking.bookingCode} • ${FixMateCategories.byId(booking.categoryId).label}',
        ),
      ),
      body: FixMateAmbientBackdrop(
        child: FixMateResponsiveContainer(
          maxWidth: 640,
          child: ListView(
            padding: const EdgeInsets.all(FixMateSpacing.lg),
            children: [
              FixMateHeroCard(
                padding: const EdgeInsets.all(FixMateSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Price (PKR)',
                      style: context.textTheme.labelMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatPkr(_total),
                      style: context.textTheme.displaySmall?.copyWith(
                        color: FixMatePalette.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Customer must explicitly accept or decline this proposal in the app.',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Price Breakdown',
                      style: context.textTheme.titleMedium,
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    FixMateTextField(
                      label: 'Service Visit / Inspection (Rs.)',
                      controller: _visitCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    FixMateTextField(
                      label: 'Labor / Work (Rs.)',
                      controller: _laborCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    FixMateTextField(
                      label:
                          'Travel Charge (Rs.) — Est: ${formatPkr(booking.estimatedTravelChargePkr)}',
                      controller: _travelCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    FixMateTextField(
                      label: 'Discount (Rs., optional)',
                      controller: _discountCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    FixMateTextField(
                      label: 'Add Note (Optional)',
                      hintText:
                          'e.g. Includes DB breaker check & socket rewiring',
                      controller: _noteCtrl,
                      maxLines: 3,
                      maxLength: 250,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: FixMateSpacing.sm),
                      Text(
                        _error!,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: colors.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: FixMateSpacing.lg),
                    FixMateButton(
                      label: 'Send Proposal',
                      size: FixMateButtonSize.lg,
                      expanded: true,
                      icon: Icons.send_rounded,
                      onPressed: () {
                        final res = store.proposeFinalPrice(
                          bookingId: booking.id,
                          providerId: user.id,
                          serviceVisitPkr:
                              int.tryParse(_visitCtrl.text.trim()) ?? -1,
                          laborWorkPkr:
                              int.tryParse(_laborCtrl.text.trim()) ?? -1,
                          travelChargePkr:
                              int.tryParse(_travelCtrl.text.trim()) ?? 0,
                          discountAmountPkr:
                              int.tryParse(_discountCtrl.text.trim()) ?? 0,
                          note: _noteCtrl.text,
                        );
                        if (res.isError) {
                          setState(() => _error = res.failure!.message);
                          return;
                        }
                        showFixMateSnack(
                          context,
                          'Proposal ${formatPkr(res.value!.totalPkr)} sent to ${booking.customerName}.',
                        );
                        if (context.canPop()) context.pop();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
