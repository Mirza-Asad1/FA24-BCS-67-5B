import 'package:flutter/material.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';
import 'fixmate_button.dart';
import 'fixmate_text_field.dart';

/// Confirmation result returned by [showFixMateConfirmDialog].
class ConfirmDialogResult {
  const ConfirmDialogResult({required this.confirmed, this.reason = ''});
  final bool confirmed;
  final String reason;
}

/// Accessible confirmation dialog for destructive or consequential actions
/// (rejecting requests, cancelling bookings, suspending accounts, etc.).
Future<ConfirmDialogResult?> showFixMateConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Keep',
  bool destructive = false,
  bool requireReason = false,
  String reasonLabel = 'Reason',
  String reasonHint = 'Provide a clear reason for the record',
}) {
  return showDialog<ConfirmDialogResult>(
    context: context,
    builder: (ctx) => _FixMateConfirmDialogBody(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
      requireReason: requireReason,
      reasonLabel: reasonLabel,
      reasonHint: reasonHint,
    ),
  );
}

class _FixMateConfirmDialogBody extends StatefulWidget {
  const _FixMateConfirmDialogBody({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.destructive,
    required this.requireReason,
    required this.reasonLabel,
    required this.reasonHint,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;
  final bool requireReason;
  final String reasonLabel;
  final String reasonHint;

  @override
  State<_FixMateConfirmDialogBody> createState() =>
      _FixMateConfirmDialogBodyState();
}

class _FixMateConfirmDialogBodyState extends State<_FixMateConfirmDialogBody> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (widget.requireReason && trimmed.length < 5) {
      setState(() => _error = 'Please enter at least 5 characters.');
      return;
    }
    Navigator.of(context)
        .pop(ConfirmDialogResult(confirmed: true, reason: trimmed));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      title: Row(
        children: [
          Icon(
            widget.destructive
                ? Icons.warning_amber_rounded
                : Icons.help_outline_rounded,
            color: widget.destructive ? colors.error : colors.primary,
          ),
          const SizedBox(width: FixMateSpacing.sm),
          Expanded(
            child: Text(widget.title, style: context.textTheme.titleLarge),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.message,
            style: context.textTheme.bodyMedium?.copyWith(
              color: colors.textSecondary,
            ),
          ),
          if (widget.requireReason) ...[
            const SizedBox(height: FixMateSpacing.lg),
            FixMateTextField(
              label: widget.reasonLabel,
              hintText: widget.reasonHint,
              controller: _controller,
              maxLines: 3,
              maxLength: 250,
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
          ],
        ],
      ),
      actions: [
        FixMateButton(
          label: widget.cancelLabel,
          variant: FixMateButtonVariant.secondary,
          size: FixMateButtonSize.sm,
          onPressed: () =>
              Navigator.of(context)
                  .pop(const ConfirmDialogResult(confirmed: false)),
        ),
        FixMateButton(
          label: widget.confirmLabel,
          variant: widget.destructive
              ? FixMateButtonVariant.destructive
              : FixMateButtonVariant.primary,
          size: FixMateButtonSize.sm,
          onPressed: _submit,
        ),
      ],
    );
  }
}
