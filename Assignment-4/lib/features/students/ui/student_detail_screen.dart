import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_page_route.dart';
import '../../../core/widgets/student_avatar.dart';
import '../../../core/widgets/sync_status_chip.dart';
import '../../../models/student.dart';
import '../../../providers/student_provider.dart';
import 'student_form_screen.dart';

class StudentDetailScreen extends StatelessWidget {
  const StudentDetailScreen({required this.student, super.key});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.read<StudentProvider>();
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 290,
            title: Text(student.name),
            actions: [
              IconButton(
                tooltip: 'Edit student',
                onPressed: () => Navigator.of(context)
                    .push(appPageRoute(StudentFormScreen(student: student))),
                icon: const Icon(Icons.edit_outlined),
              ),
              const SizedBox(width: 8),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      theme.colorScheme.primary,
                      theme.colorScheme.secondary,
                    ],
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 58, bottom: 20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        StudentAvatar(
                          student: student,
                          radius: 48,
                          heroTag: 'student-avatar-${student.id}',
                        ),
                        const SizedBox(height: 12),
                        Text(
                          student.name,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          student.department,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: .85),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SyncStatusChip(student.syncStatus),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
            sliver: SliverList.list(
              children: [
                _InformationCard(
                  title: 'Personal',
                  icon: Icons.person_outline_rounded,
                  rows: [
                    _InfoRow(
                      'Gender',
                      student.gender ?? 'Not specified',
                      Icons.person_2_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _InformationCard(
                  title: 'Academic',
                  icon: Icons.school_outlined,
                  rows: [
                    _InfoRow(
                        'Roll number', student.rollNo, Icons.badge_outlined),
                    _InfoRow('Registration', student.regNo,
                        Icons.confirmation_number_outlined),
                    _InfoRow('Semester', 'Semester ${student.semester}',
                        Icons.timeline_outlined),
                    _InfoRow('Department', student.department,
                        Icons.apartment_outlined),
                  ],
                ),
                const SizedBox(height: 14),
                _InformationCard(
                  title: 'Contact',
                  icon: Icons.contact_phone_outlined,
                  rows: [
                    _InfoRow(
                      'Phone',
                      student.phone,
                      Icons.phone_outlined,
                      onTap: student.phone.isEmpty
                          ? null
                          : () => _launchContact(
                                context,
                                Uri(scheme: 'tel', path: student.phone),
                              ),
                    ),
                    _InfoRow(
                      'Email',
                      student.email.isEmpty ? 'Not provided' : student.email,
                      Icons.email_outlined,
                      onTap: student.email.isEmpty
                          ? null
                          : () => _launchContact(
                                context,
                                Uri(scheme: 'mailto', path: student.email),
                              ),
                    ),
                    _InfoRow(
                      'Address',
                      student.address.isEmpty
                          ? 'Not provided'
                          : student.address,
                      Icons.home_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _SyncTimeline(student: student),
                if (student.syncStatus == SyncStatus.failed &&
                    student.lastError != null) ...[
                  const SizedBox(height: 14),
                  Card(
                    color: AppTheme.failed.withValues(alpha: .08),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Sync issue: ${student.lastError}',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: AppTheme.failed),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _confirmDelete(context, provider),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.failed,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          appPageRoute(StudentFormScreen(student: student)),
                        ),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit student'),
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

  Future<void> _launchContact(BuildContext context, Uri uri) async {
    final canLaunch = await canLaunchUrl(uri);
    final launched =
        canLaunch && await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('This action is not available on this device.')),
      );
    }
  }

  Future<void> _confirmDelete(
      BuildContext context, StudentProvider provider) async {
    final delete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete student?'),
        content: Text('${student.name} will be removed after syncing.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (delete == true && context.mounted) {
      await provider.delete(student.id);
      if (context.mounted) Navigator.pop(context);
    }
  }
}

class _InformationCard extends StatelessWidget {
  const _InformationCard({
    required this.title,
    required this.icon,
    required this.rows,
  });

  final String title;
  final IconData icon;
  final List<_InfoRow> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final row in rows) _InformationRow(row: row),
          ],
        ),
      ),
    );
  }
}

class _InfoRow {
  const _InfoRow(this.label, this.value, this.icon, {this.onTap});

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;
}

class _InformationRow extends StatelessWidget {
  const _InformationRow({required this.row});

  final _InfoRow row;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: row.onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(row.icon, size: 19, color: color),
            const SizedBox(width: 12),
            SizedBox(
              width: 110,
              child: Text(row.label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: color,
                      )),
            ),
            Expanded(
              child: Text(
                row.value,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (row.onTap != null)
              Icon(Icons.open_in_new, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}

class _SyncTimeline extends StatelessWidget {
  const _SyncTimeline({required this.student});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (student.syncStatus) {
      SyncStatus.pending => AppTheme.pending,
      SyncStatus.syncing => AppTheme.syncing,
      SyncStatus.synced => AppTheme.synced,
      SyncStatus.failed => AppTheme.failed,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.sync_alt, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Text(
                  'Record activity',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _TimelineItem(
              icon: Icons.add_circle_outline,
              color: AppTheme.synced,
              title: 'Created on ${_date(student.createdAt)}',
              last: false,
            ),
            _TimelineItem(
              icon: Icons.update,
              color: color,
              title: 'Current status: ${_statusLabel(student.syncStatus)}',
              subtitle: 'Last updated ${_date(student.updatedAt)}',
              last: true,
            ),
          ],
        ),
      ),
    );
  }

  String _date(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _statusLabel(SyncStatus status) =>
      status.name[0].toUpperCase() + status.name.substring(1);
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.last,
    this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Icon(icon, size: 19, color: color),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.bodyMedium),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
