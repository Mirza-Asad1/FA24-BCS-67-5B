import 'package:flutter/material.dart';

import '../core/theme/fixmate_theme.dart';
import '../core/theme/fixmate_tokens.dart';
import '../core/widgets/widgets.dart';
import '../domain/entities/entities.dart';
import '../domain/enums/domain_enums.dart';
import 'formatters.dart';
import 'receipt_pdf_service.dart';

class FixMateAvatar extends StatelessWidget {
  const FixMateAvatar({
    super.key,
    required this.initials,
    this.size = 54,
    this.startColor = FixMatePalette.avatarStart,
    this.endColor = FixMatePalette.avatarEnd,
    this.showOnlineDot = false,
    this.isOnline = false,
  });

  final String initials;
  final double size;
  final Color startColor;
  final Color endColor;
  final bool showOnlineDot;
  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [startColor, endColor],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.32),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            initials,
            style: context.textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontSize: size * 0.30,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
        if (showOnlineDot)
          Positioned(
            right: 1,
            bottom: 1,
            child: Container(
              width: size * 0.25,
              height: size * 0.25,
              decoration: BoxDecoration(
                color: isOnline ? const Color(0xFF3DDC84) : colors.textMuted,
                shape: BoxShape.circle,
                border: Border.all(color: colors.background, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

FixMateBadgeTone bookingStatusTone(BookingStatus status) => switch (status) {
  BookingStatus.pendingProviderResponse => FixMateBadgeTone.warning,
  BookingStatus.confirmed => FixMateBadgeTone.info,
  BookingStatus.providerArrived => FixMateBadgeTone.gold,
  BookingStatus.inProgress => FixMateBadgeTone.emerald,
  BookingStatus.completed => FixMateBadgeTone.emerald,
  BookingStatus.rejected => FixMateBadgeTone.error,
  BookingStatus.expired => FixMateBadgeTone.neutral,
  BookingStatus.cancelled => FixMateBadgeTone.error,
};

FixMateBadgeTone accountStatusTone(AccountStatus status) => switch (status) {
  AccountStatus.active => FixMateBadgeTone.emerald,
  AccountStatus.pendingVerification => FixMateBadgeTone.warning,
  AccountStatus.suspended => FixMateBadgeTone.error,
  AccountStatus.rejected => FixMateBadgeTone.error,
};

FixMateBadgeTone moderationTone(ModerationStatus status) => switch (status) {
  ModerationStatus.approved => FixMateBadgeTone.emerald,
  ModerationStatus.pendingReview => FixMateBadgeTone.warning,
  ModerationStatus.flagged => FixMateBadgeTone.error,
  ModerationStatus.removed => FixMateBadgeTone.neutral,
};

FixMateBadgeTone disputeTone(DisputeStatus status) => switch (status) {
  DisputeStatus.open => FixMateBadgeTone.warning,
  DisputeStatus.underReview => FixMateBadgeTone.info,
  DisputeStatus.resolved => FixMateBadgeTone.emerald,
  DisputeStatus.dismissed => FixMateBadgeTone.neutral,
};

FixMateBadgeTone noShowTone(NoShowReviewStatus status) => switch (status) {
  NoShowReviewStatus.submitted => FixMateBadgeTone.warning,
  NoShowReviewStatus.underReview => FixMateBadgeTone.info,
  NoShowReviewStatus.confirmed => FixMateBadgeTone.error,
  NoShowReviewStatus.dismissed => FixMateBadgeTone.neutral,
};

void showFixMateSnack(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: isError
            ? FixMatePalette.errorSoft
            : FixMatePalette.surfaceSubtle,
        content: Text(message),
      ),
    );
}

/// Visual preview tile for provider-submitted portfolio items (clearly labeled).
class PortfolioVisualCard extends StatelessWidget {
  const PortfolioVisualCard({super.key, required this.item, this.onRemove});

  final PortfolioItem item;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final (icon, gradA, gradB) = switch (item.themeKey) {
      'plumbing' => (
        Icons.plumbing_rounded,
        const Color(0xFF1F6680),
        const Color(0xFF0E3444),
      ),
      'ac' => (
        Icons.ac_unit_rounded,
        const Color(0xFF24565C),
        const Color(0xFF17363B),
      ),
      'carpentry' => (
        Icons.handyman_rounded,
        const Color(0xFF8C6239),
        const Color(0xFF4B321A),
      ),
      _ => (
        Icons.bolt_rounded,
        const Color(0xFF6B5423),
        const Color(0xFF3B2F16),
      ),
    };

    return FixMateCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 112,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(FixMateRadius.lg),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [gradA, gradB],
              ),
            ),
            child: Stack(
              children: [
                Center(
                  child: Icon(
                    icon,
                    size: 40,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: FixMateStatusBadge(
                    label: 'Provider-submitted',
                    tone: FixMateBadgeTone.gold,
                    compact: true,
                  ),
                ),
                if (onRemove != null)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: InkWell(
                      onTap: onRemove,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(FixMateSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleSmall,
                      ),
                    ),
                    FixMateStatusBadge(
                      label: item.moderationStatus.label,
                      tone: moderationTone(item.moderationStatus),
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(item.caption, style: context.textTheme.bodySmall),
                const SizedBox(height: 4),
                Text(
                  'Uploaded ${formatDateShort(item.createdAt)}',
                  style: context.textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens a clean frosted-glass receipt viewer and generates real PDF bytes
/// via `ReceiptPdfService` when the user taps "Generate PDF Receipt".
Future<void> showReceiptViewerSheet(
  BuildContext context, {
  required ReceiptRecord receipt,
  PriceProposal? acceptedProposal,
}) {
  return showFixMateGlassSheet<void>(
    context: context,
    title: 'Service Receipt',
    subtitle: receipt.receiptNumber,
    builder: (ctx) => _ReceiptSheetContent(
      receipt: receipt,
      acceptedProposal: acceptedProposal,
    ),
  );
}

class _ReceiptSheetContent extends StatefulWidget {
  const _ReceiptSheetContent({required this.receipt, this.acceptedProposal});

  final ReceiptRecord receipt;
  final PriceProposal? acceptedProposal;

  @override
  State<_ReceiptSheetContent> createState() => _ReceiptSheetContentState();
}

class _ReceiptSheetContentState extends State<_ReceiptSheetContent> {
  bool _generating = false;
  int? _lastPdfBytes;

  Future<void> _generatePdf() async {
    setState(() => _generating = true);
    try {
      final bytes = await ReceiptPdfService.buildReceiptPdf(
        receipt: widget.receipt,
        acceptedProposal: widget.acceptedProposal,
      );
      if (!mounted) return;
      setState(() => _lastPdfBytes = bytes.length);
      showFixMateSnack(
        context,
        'PDF receipt generated (${(bytes.length / 1024).toStringAsFixed(1)} KB) — ready to share/save.',
      );
    } catch (err) {
      if (!mounted) return;
      showFixMateSnack(context, 'Failed to generate PDF: $err', isError: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.receipt;
    final p = widget.acceptedProposal;
    final colors = context.fmColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FixMateHeroCard(
          padding: const EdgeInsets.all(FixMateSpacing.lg),
          child: Row(
            children: [
              const Expanded(
                child: FixMateBrandLockup(
                  logoSize: 32,
                  compact: true,
                  darkBackground: true,
                  tagline: 'Official Payment Record',
                ),
              ),
              FixMateStatusBadge(
                label: r.statusLabel,
                tone: FixMateBadgeTone.gold,
                compact: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: FixMateSpacing.md),
        FixMateCard(
          child: Column(
            children: [
              _line(context, 'Receipt ID', r.receiptNumber),
              _line(context, 'Booking ID', '#${r.bookingCode}'),
              _line(context, 'Customer', r.customerName),
              _line(context, 'Provider', r.providerName),
              _line(context, 'Service', r.serviceLabel),
              _line(context, 'Method', r.method.label),
              _line(context, 'Issued', formatDateTime(r.issuedAt)),
              if (p != null) ...[
                const Divider(height: 20),
                _line(context, 'Service Visit', formatPkr(p.serviceVisitPkr)),
                _line(context, 'Work & Labor', formatPkr(p.laborWorkPkr)),
                if (p.travelChargePkr > 0)
                  _line(context, 'Travel Charge', formatPkr(p.travelChargePkr)),
                if (p.discountAmountPkr > 0)
                  _line(
                    context,
                    'Discount',
                    '-${formatPkr(p.discountAmountPkr)}',
                  ),
              ],
              const Divider(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Total Amount', style: context.textTheme.titleMedium),
                  Text(
                    formatPkr(r.amountPkr),
                    style: context.textTheme.headlineSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_lastPdfBytes != null) ...[
          const SizedBox(height: FixMateSpacing.sm),
          FixMateDisclaimerBanner(
            icon: Icons.picture_as_pdf_outlined,
            title: 'PDF Receipt Built',
            message:
                'Valid PDF document generated (${(_lastPdfBytes! / 1024).toStringAsFixed(1)} KB). File saving/share sheet attaches on native Android/iOS builds.',
            tone: FixMateBannerTone.emerald,
          ),
        ],
        const SizedBox(height: FixMateSpacing.lg),
        FixMateButton(
          label: 'Generate PDF Receipt',
          icon: Icons.picture_as_pdf_rounded,
          isLoading: _generating,
          expanded: true,
          onPressed: _generatePdf,
        ),
      ],
    );
  }

  Widget _line(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: context.textTheme.bodySmall)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: context.textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}
