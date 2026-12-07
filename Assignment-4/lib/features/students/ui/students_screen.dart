import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../../config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_page_route.dart';
import '../../../core/widgets/student_avatar.dart';
import '../../../core/widgets/sync_status_chip.dart';
import '../../../models/student.dart';
import '../../../providers/student_provider.dart';
import 'student_detail_screen.dart';
import 'student_form_screen.dart';

enum _StudentSort { name, rollNumber, recentlyAdded }

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  int? _semester;
  SyncStatus? _status;
  _StudentSort _sort = _StudentSort.recentlyAdded;
  bool _showFabLabel = true;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value, StudentProvider provider) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 280), () {
      if (mounted) provider.setQuery(value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final students = provider.students.where((student) {
      if (_semester != null && student.semester != _semester) return false;
      if (_status != null && student.syncStatus != _status) return false;
      return true;
    }).toList()
      ..sort(_compareStudents);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            Navigator.of(context).push(appPageRoute(const StudentFormScreen())),
        icon: const Icon(Icons.person_add_alt_1),
        label: AnimatedSize(
          duration: const Duration(milliseconds: 180),
          child: _showFabLabel
              ? const Text('Add student')
              : const SizedBox.shrink(),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: provider.retry,
        child: NotificationListener<UserScrollNotification>(
          onNotification: (notification) {
            final show = notification.direction != ScrollDirection.reverse;
            if (show != _showFabLabel) setState(() => _showFabLabel = show);
            return false;
          },
          child: AnimationLimiter(
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  pinned: true,
                  floating: true,
                  expandedHeight: 142,
                  title: const Text('Students'),
                  flexibleSpace: FlexibleSpaceBar(
                    background: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Theme.of(context).colorScheme.primary,
                            Theme.of(context).colorScheme.secondary,
                          ],
                        ),
                      ),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 22),
                          child: Text(
                            '${provider.total} student records',
                            style:
                                Theme.of(context).textTheme.bodyLarge?.copyWith(
                                      color: Colors.white.withValues(alpha: .9),
                                    ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: SearchBar(
                      controller: _searchController,
                      hintText: 'Search name, roll, registration or phone',
                      leading: const Icon(Icons.search),
                      trailing: [
                        if (_searchController.text.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchController.clear();
                              _searchDebounce?.cancel();
                              provider.setQuery('');
                              setState(() {});
                            },
                            icon: const Icon(Icons.close),
                          ),
                        IconButton(
                          tooltip: 'Sort students',
                          onPressed: _showSortOptions,
                          icon: const Icon(Icons.sort),
                        ),
                      ],
                      onChanged: (value) {
                        _onSearchChanged(value, provider);
                        setState(() {});
                      },
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: _FilterBar(
                    department: provider.dept,
                    semester: _semester,
                    status: _status,
                    onDepartmentChanged: provider.setDept,
                    onSemesterChanged: (value) =>
                        setState(() => _semester = value),
                    onStatusChanged: (value) => setState(() => _status = value),
                  ),
                ),
                if (students.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyStudents(
                      hasAnyStudents: provider.total > 0,
                      onAdd: () => Navigator.of(context)
                          .push(appPageRoute(const StudentFormScreen())),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 100),
                    sliver: SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.crossAxisExtent;
                        if (width >= 820) {
                          final columns = width >= 1250 ? 3 : 2;
                          return SliverGrid(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: columns,
                              mainAxisExtent: 142,
                              crossAxisSpacing: 14,
                              mainAxisSpacing: 14,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _animatedStudentCard(
                                students[index],
                                index,
                                provider,
                              ),
                              childCount: students.length,
                            ),
                          );
                        }
                        return SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _animatedStudentCard(
                                students[index],
                                index,
                                provider,
                              ),
                            ),
                            childCount: students.length,
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _animatedStudentCard(
      Student student, int index, StudentProvider provider) {
    return AnimationConfiguration.staggeredList(
      position: index,
      duration: const Duration(milliseconds: 360),
      child: SlideAnimation(
        verticalOffset: 14,
        child: FadeInAnimation(
          child: _StudentTile(
            student: student,
            onOpen: () => Navigator.of(context).push(
              appPageRoute(StudentDetailScreen(student: student)),
            ),
            onEdit: () => Navigator.of(context).push(
              appPageRoute(StudentFormScreen(student: student)),
            ),
            onDelete: () => _confirmDelete(student, provider),
          ),
        ),
      ),
    );
  }

  int _compareStudents(Student a, Student b) => switch (_sort) {
        _StudentSort.name =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        _StudentSort.rollNumber =>
          a.rollNo.toLowerCase().compareTo(b.rollNo.toLowerCase()),
        _StudentSort.recentlyAdded => b.createdAt.compareTo(a.createdAt),
      };

  Future<void> _showSortOptions() async {
    final value = await showModalBottomSheet<_StudentSort>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sort students',
                  style: Theme.of(context).textTheme.titleLarge),
              for (final item in _StudentSort.values)
                ListTile(
                  title: Text(switch (item) {
                    _StudentSort.name => 'Name',
                    _StudentSort.rollNumber => 'Roll number',
                    _StudentSort.recentlyAdded => 'Recently added',
                  }),
                  trailing: _sort == item
                      ? Icon(Icons.check,
                          color: Theme.of(context).colorScheme.primary)
                      : null,
                  selected: _sort == item,
                  onTap: () => Navigator.pop(context, item),
                ),
            ],
          ),
        ),
      ),
    );
    if (value != null) setState(() => _sort = value);
  }

  Future<void> _confirmDelete(Student student, StudentProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete student?'),
        content: Text(
          '${student.name} will be removed from this device and the cloud after sync.',
        ),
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
    if (confirmed != true) return;

    HapticFeedback.mediumImpact();
    await provider.delete(student.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${student.name} deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => _restoreStudent(student, provider),
          ),
        ),
      );
  }

  Future<void> _restoreStudent(
      Student student, StudentProvider provider) async {
    final error = await provider.save(
      existing: student,
      name: student.name,
      rollNo: student.rollNo,
      regNo: student.regNo,
      phone: student.phone,
      email: student.email,
      department: student.department,
      semester: student.semester,
      address: student.address,
      photoBytes: student.photoBytes,
      photoMimeType: student.photoMimeType,
    );
    if (error != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.department,
    required this.semester,
    required this.status,
    required this.onDepartmentChanged,
    required this.onSemesterChanged,
    required this.onStatusChanged,
  });

  final String? department;
  final int? semester;
  final SyncStatus? status;
  final ValueChanged<String?> onDepartmentChanged;
  final ValueChanged<int?> onSemesterChanged;
  final ValueChanged<SyncStatus?> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: PopupMenuButton<String?>(
              tooltip: 'Filter by department',
              onSelected: onDepartmentChanged,
              itemBuilder: (context) => [
                const PopupMenuItem(
                    value: null, child: Text('All departments')),
                for (final value in AppConfig.departments)
                  PopupMenuItem(value: value, child: Text(value)),
              ],
              child: Chip(
                avatar: const Icon(Icons.apartment, size: 17),
                label: Text(department ?? 'Department'),
                deleteIcon: department == null
                    ? null
                    : const Icon(Icons.close, size: 17),
                onDeleted:
                    department == null ? null : () => onDepartmentChanged(null),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: PopupMenuButton<int?>(
              tooltip: 'Filter by semester',
              onSelected: onSemesterChanged,
              itemBuilder: (context) => [
                const PopupMenuItem(value: null, child: Text('All semesters')),
                for (var value = 1; value <= 8; value++)
                  PopupMenuItem(value: value, child: Text('Semester $value')),
              ],
              child: Chip(
                avatar: const Icon(Icons.timeline, size: 17),
                label: Text(semester == null ? 'Semester' : 'Sem $semester'),
                deleteIcon:
                    semester == null ? null : const Icon(Icons.close, size: 17),
                onDeleted:
                    semester == null ? null : () => onSemesterChanged(null),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: PopupMenuButton<SyncStatus?>(
              tooltip: 'Filter by sync status',
              onSelected: onStatusChanged,
              itemBuilder: (context) => [
                const PopupMenuItem(value: null, child: Text('All statuses')),
                for (final value in SyncStatus.values)
                  PopupMenuItem(
                    value: value,
                    child: Text(
                        value.name[0].toUpperCase() + value.name.substring(1)),
                  ),
              ],
              child: Chip(
                avatar: const Icon(Icons.sync, size: 17),
                label: Text(status == null
                    ? 'Sync status'
                    : status!.name[0].toUpperCase() +
                        status!.name.substring(1)),
                deleteIcon:
                    status == null ? null : const Icon(Icons.close, size: 17),
                onDeleted: status == null ? null : () => onStatusChanged(null),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({
    required this.student,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final Student student;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Slidable(
      key: ValueKey(student.id),
      startActionPane: ActionPane(
        motion: const StretchMotion(),
        extentRatio: .25,
        children: [
          SlidableAction(
            onPressed: (_) => onEdit(),
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
            icon: Icons.edit_outlined,
            label: 'Edit',
            borderRadius: BorderRadius.circular(16),
          ),
        ],
      ),
      endActionPane: ActionPane(
        motion: const StretchMotion(),
        extentRatio: .25,
        children: [
          SlidableAction(
            onPressed: (_) => onDelete(),
            backgroundColor: AppTheme.failed,
            foregroundColor: Colors.white,
            icon: Icons.delete_outline,
            label: 'Delete',
            borderRadius: BorderRadius.circular(16),
          ),
        ],
      ),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                StudentAvatar(
                  student: student,
                  radius: 27,
                  heroTag: 'student-avatar-${student.id}',
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        student.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${student.rollNo}  ·  ${student.department}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _SemesterBadge(student.semester),
                          SyncStatusChip(student.syncStatus),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right,
                    color: Theme.of(context).colorScheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SemesterBadge extends StatelessWidget {
  const _SemesterBadge(this.semester);

  final int semester;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'Sem $semester',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _EmptyStudents extends StatelessWidget {
  const _EmptyStudents({
    required this.hasAnyStudents,
    required this.onAdd,
  });

  final bool hasAnyStudents;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    theme.colorScheme.primaryContainer,
                    theme.colorScheme.secondaryContainer,
                  ],
                ),
              ),
              child: Icon(
                hasAnyStudents
                    ? Icons.search_off_rounded
                    : Icons.school_rounded,
                size: 48,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              hasAnyStudents
                  ? 'No matching students'
                  : 'Start with your first student',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              hasAnyStudents
                  ? 'Try another search or clear the selected filters.'
                  : 'Keep student details organized and synced in one place.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (!hasAnyStudents) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Add student'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
