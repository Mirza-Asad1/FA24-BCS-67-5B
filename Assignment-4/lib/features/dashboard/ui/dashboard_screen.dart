import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:file_saver/file_saver.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_page_route.dart';
import '../../../core/widgets/section_title.dart';
import '../../../core/widgets/student_avatar.dart';
import '../../../core/widgets/sync_status_chip.dart';
import '../../../models/student.dart';
import '../../../providers/student_provider.dart';
import '../../students/ui/student_detail_screen.dart';
import '../../students/ui/student_form_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final students = [...provider.students]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final theme = Theme.of(context);
    final today = DateTime.now();
    final greeting = switch (today.hour) {
      < 12 => 'Good morning',
      < 17 => 'Good afternoon',
      _ => 'Good evening',
    };

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$greeting, Admin',
                            style: theme.textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _formatDate(today),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Export student list',
                      onPressed: students.isEmpty
                          ? null
                          : () => _exportStudents(context, students),
                      icon: const Icon(Icons.download_outlined),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              sliver: SliverList.list(
                children: [
                  _StatisticsGrid(provider: provider),
                  const SizedBox(height: 24),
                  _CloudSyncCard(provider: provider),
                  const SizedBox(height: 28),
                  const SectionTitle('Student insights'),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final chartWidth = constraints.maxWidth >= 900
                          ? (constraints.maxWidth - 16) / 2
                          : constraints.maxWidth;
                      return Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          SizedBox(
                            width: chartWidth,
                            child: _DepartmentChart(students: students),
                          ),
                          SizedBox(
                            width: chartWidth,
                            child: _SemesterChart(students: students),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 28),
                  const SectionTitle('Recently added'),
                  const SizedBox(height: 12),
                  if (students.isEmpty)
                    _EmptyRecent(onAdd: () => _openForm(context))
                  else
                    SizedBox(
                      height: 150,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: students.length > 10 ? 10 : students.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) =>
                            _RecentStudentCard(student: students[index]),
                      ),
                    ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _openForm(context),
                        icon: const Icon(Icons.person_add_alt_1),
                        label: const Text('Add student'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => provider.retry(),
                        icon: const Icon(Icons.sync),
                        label: const Text('Sync now'),
                      ),
                      OutlinedButton.icon(
                        onPressed: students.isEmpty
                            ? null
                            : () => _exportStudents(context, students),
                        icon: const Icon(Icons.file_download_outlined),
                        label: const Text('Export CSV'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportStudents(
      BuildContext context, List<Student> students) async {
    final rows = <List<dynamic>>[
      [
        'Name',
        'Gender',
        'Roll number',
        'Registration number',
        'Phone',
        'Email',
        'Department',
        'Semester',
        'Sync status'
      ],
      for (final student in students)
        [
          student.name,
          student.gender ?? '',
          student.rollNo,
          student.regNo,
          student.phone,
          student.email,
          student.department,
          student.semester,
          student.syncStatus.name,
        ],
    ];
    try {
      await FileSaver.instance.saveFile(
        name: 'student_records',
        bytes: Uint8List.fromList(
          utf8.encode(csv.encode(rows)),
        ),
        fileExtension: 'csv',
        mimeType: MimeType.other,
        customMimeType: 'text/csv',
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Student list exported.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not export students: $error')),
        );
      }
    }
  }

  Future<void> _openForm(BuildContext context) async {
    await Navigator.of(context).push(appPageRoute(const StudentFormScreen()));
  }

  String _formatDate(DateTime date) =>
      '${_weekday(date.weekday)}, ${_month(date.month)} ${date.day}, ${date.year}';

  String _weekday(int weekday) => const [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ][weekday - 1];

  String _month(int month) => const [
        'January',
        'February',
        'March',
        'April',
        'May',
        'June',
        'July',
        'August',
        'September',
        'October',
        'November',
        'December',
      ][month - 1];
}

class _StatisticsGrid extends StatelessWidget {
  const _StatisticsGrid({required this.provider});

  final StudentProvider provider;

  @override
  Widget build(BuildContext context) {
    final items = [
      _StatData('Total students', provider.total, Icons.groups_2_outlined,
          AppTheme.indigo),
      _StatData('Departments', AppConfig.departments.length,
          Icons.apartment_rounded, AppTheme.cyan),
      _StatData(
        'Pending sync',
        provider.count(SyncStatus.pending),
        Icons.cloud_upload_outlined,
        AppTheme.pending,
      ),
      _StatData(
        'Synced',
        provider.count(SyncStatus.synced),
        Icons.cloud_done_outlined,
        AppTheme.synced,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1100
            ? 4
            : constraints.maxWidth >= 600
                ? 2
                : 1;
        final width = (constraints.maxWidth - 16 * (columns - 1)) / columns;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final item in items)
              SizedBox(width: width, child: _StatCard(data: item)),
          ],
        );
      },
    );
  }
}

class _StatData {
  const _StatData(this.label, this.value, this.icon, this.color);

  final String label;
  final int value;
  final IconData icon;
  final Color color;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.data});

  final _StatData data;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: data.color.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(data.icon, color: data.color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TweenAnimationBuilder<int>(
                    tween: IntTween(begin: 0, end: data.value),
                    duration: const Duration(milliseconds: 700),
                    builder: (_, value, __) => Text(
                      '$value',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    data.label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CloudSyncCard extends StatelessWidget {
  const _CloudSyncCard({required this.provider});

  final StudentProvider provider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: provider.sync.isOnline,
      builder: (context, online, _) {
        final signedIn = Supabase.instance.client.auth.currentUser != null;
        final lastSynced = provider.students
            .where((student) => student.syncStatus == SyncStatus.synced)
            .fold<int>(
                0,
                (latest, student) =>
                    student.updatedAt > latest ? student.updatedAt : latest);
        final lastText = lastSynced == 0
            ? 'No synced records yet'
            : 'Latest record synced ${_relativeTime(lastSynced)}';
        final color = !online
            ? AppTheme.failed
            : signedIn
                ? AppTheme.synced
                : AppTheme.pending;

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: [
                theme.colorScheme.primary,
                theme.colorScheme.secondary,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.primary.withValues(alpha: .18),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(16),
                ),
                child:
                    const Icon(Icons.cloud_sync_rounded, color: Colors.white),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cloud sync',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      !signedIn
                          ? 'Sign in to sync · ${provider.count(SyncStatus.pending)} pending'
                          : '$lastText · ${provider.count(SyncStatus.pending)} pending',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: .82)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: .45),
                      blurRadius: 12,
                      spreadRadius: 2,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                !online
                    ? 'Offline'
                    : signedIn
                        ? 'Online'
                        : 'Sign in',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _relativeTime(int timestamp) {
    final difference = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(timestamp),
    );
    if (difference.inMinutes < 1) return 'just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m ago';
    if (difference.inDays < 1) return '${difference.inHours}h ago';
    return '${difference.inDays}d ago';
  }
}

class _DepartmentChart extends StatelessWidget {
  const _DepartmentChart({required this.students});

  final List<Student> students;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final counts = {
      for (final department in AppConfig.departments)
        department: students.where((s) => s.department == department).length,
    }..removeWhere((_, count) => count == 0);
    final entries = counts.entries.toList();
    final colors = [
      theme.colorScheme.primary,
      theme.colorScheme.secondary,
      const Color(0xFF22C55E),
      const Color(0xFFF59E0B),
      const Color(0xFFEC4899),
      const Color(0xFF8B5CF6),
      const Color(0xFF0EA5E9),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Students by department',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            SizedBox(
              height: 190,
              child: students.isEmpty
                  ? const _ChartEmpty()
                  : PieChart(
                      PieChartData(
                        centerSpaceRadius: 48,
                        sectionsSpace: 3,
                        sections: [
                          for (var i = 0; i < entries.length; i++)
                            PieChartSectionData(
                              value: entries[i].value.toDouble(),
                              color: colors[i % colors.length],
                              radius: 25,
                              title: '${entries[i].value}',
                              titleStyle: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                      duration: const Duration(milliseconds: 600),
                    ),
            ),
            if (entries.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < entries.length; i++)
                    _LegendItem(
                      color: colors[i % colors.length],
                      label: entries[i].key,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SemesterChart extends StatelessWidget {
  const _SemesterChart({required this.students});

  final List<Student> students;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final counts = List.generate(
      8,
      (index) =>
          students.where((student) => student.semester == index + 1).length,
    );
    final maxCount = counts.fold<int>(
        0, (maximum, count) => count > maximum ? count : maximum);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Students by semester',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 18),
            SizedBox(
              height: 210,
              child: BarChart(
                BarChartData(
                  maxY: (maxCount + 1).toDouble(),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: theme.colorScheme.outlineVariant
                          .withValues(alpha: .5),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    for (var i = 0; i < counts.length; i++)
                      BarChartGroupData(
                        x: i + 1,
                        barRods: [
                          BarChartRodData(
                            toY: counts[i].toDouble(),
                            color: theme.colorScheme.primary,
                            width: 17,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ],
                      ),
                  ],
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, _) => Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${value.toInt()}',
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                duration: const Duration(milliseconds: 600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _ChartEmpty extends StatelessWidget {
  const _ChartEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.pie_chart_outline,
              size: 38, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 8),
          Text('Add students to see insights',
              style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _RecentStudentCard extends StatelessWidget {
  const _RecentStudentCard({required this.student});

  final Student student;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 235,
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context).push(
            appPageRoute(StudentDetailScreen(student: student)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                StudentAvatar(
                  student: student,
                  radius: 25,
                  heroTag: 'student-avatar-${student.id}',
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(student.rollNo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 7),
                      SyncStatusChip(student.syncStatus, compact: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyRecent extends StatelessWidget {
  const _EmptyRecent({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(Icons.school_outlined,
                size: 36, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 14),
            const Expanded(
                child: Text('Your recently added students will appear here.')),
            TextButton(onPressed: onAdd, child: const Text('Add one')),
          ],
        ),
      ),
    );
  }
}
