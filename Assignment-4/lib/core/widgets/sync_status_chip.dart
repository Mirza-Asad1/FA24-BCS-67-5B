import 'package:flutter/material.dart';

import '../../models/student.dart';
import '../theme/app_theme.dart';

class SyncStatusChip extends StatelessWidget {
  const SyncStatusChip(this.status, {super.key, this.compact = false});

  final SyncStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (status) {
      SyncStatus.pending => ('Pending', AppTheme.pending, Icons.schedule),
      SyncStatus.syncing => ('Syncing', AppTheme.syncing, Icons.sync),
      SyncStatus.synced => ('Synced', AppTheme.synced, Icons.cloud_done),
      SyncStatus.failed => ('Failed', AppTheme.failed, Icons.error_outline),
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 5 : 7,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          if (!compact) ...[
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}
