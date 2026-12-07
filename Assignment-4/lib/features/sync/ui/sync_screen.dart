import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_page_route.dart';
import '../../../core/widgets/student_avatar.dart';
import '../../../core/widgets/sync_status_chip.dart';
import '../../../models/student.dart';
import '../../../providers/student_provider.dart';
import '../../settings/ui/sign_in_screen.dart';

class SyncScreen extends StatelessWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final students = provider.students;
    final pending = provider.count(SyncStatus.pending);
    final syncing = provider.count(SyncStatus.syncing);
    final synced = provider.count(SyncStatus.synced);
    final failed = provider.count(SyncStatus.failed);
    final signedIn = Supabase.instance.client.auth.currentUser != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Sync center')),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            sliver: SliverList.list(
              children: [
                _ConnectivityBanner(provider: provider),
                if (!signedIn) ...[
                  const SizedBox(height: 12),
                  _SignInPrompt(
                    onSignIn: () => Navigator.of(context)
                        .push(appPageRoute(const SignInScreen())),
                  ),
                ],
                const SizedBox(height: 16),
                _SyncOverview(
                  provider: provider,
                  pending: pending,
                  syncing: syncing,
                  failed: failed,
                  signedIn: signedIn,
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth >= 700
                        ? (constraints.maxWidth - 24) / 4
                        : (constraints.maxWidth - 12) / 2;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _CountCard(
                          width: width,
                          label: 'Pending',
                          count: pending,
                          color: AppTheme.pending,
                        ),
                        _CountCard(
                          width: width,
                          label: 'Syncing',
                          count: syncing,
                          color: AppTheme.syncing,
                        ),
                        _CountCard(
                          width: width,
                          label: 'Synced',
                          count: synced,
                          color: AppTheme.synced,
                        ),
                        _CountCard(
                          width: width,
                          label: 'Failed',
                          count: failed,
                          color: AppTheme.failed,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            signedIn && failed > 0 ? provider.retry : null,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry failed'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: signedIn ? provider.retry : null,
                        icon: const Icon(Icons.sync),
                        label: const Text('Sync all'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Student sync status',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      '${provider.total} records',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (students.isEmpty)
                  const _EmptySyncRecords()
                else
                  for (final student in students)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _SyncRecordTile(student: student),
                    ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline,
                            color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Sync runs automatically when connectivity returns. '
                            'The current sync service does not keep a historical event log.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectivityBanner extends StatelessWidget {
  const _ConnectivityBanner({required this.provider});

  final StudentProvider provider;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: provider.sync.isOnline,
      builder: (context, online, _) {
        final signedIn = Supabase.instance.client.auth.currentUser != null;
        final color = !online
            ? AppTheme.failed
            : signedIn
                ? AppTheme.synced
                : AppTheme.pending;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            alignment: Alignment.topCenter,
            child: child,
          ),
          child: Container(
            key: ValueKey(online),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  online ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                  color: color,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    !online
                        ? 'You’re offline — changes are saved locally'
                        : signedIn
                            ? 'Online — background sync is available'
                            : 'Online — sign in to enable cloud sync',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SyncOverview extends StatelessWidget {
  const _SyncOverview({
    required this.provider,
    required this.pending,
    required this.syncing,
    required this.failed,
    required this.signedIn,
  });

  final StudentProvider provider;
  final int pending;
  final int syncing;
  final int failed;
  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: provider.sync.isOnline,
      builder: (context, online, _) => ValueListenableBuilder<bool>(
        valueListenable: provider.sync.isSyncing,
        builder: (context, isSyncing, _) {
          final color = !online
              ? AppTheme.pending
              : !signedIn
                  ? AppTheme.pending
                  : failed > 0
                      ? AppTheme.failed
                      : isSyncing || syncing > 0
                          ? AppTheme.syncing
                          : AppTheme.synced;
          final title = !online
              ? 'Waiting for connection'
              : !signedIn
                  ? 'Sign in to sync'
                  : failed > 0
                      ? 'Some records need attention'
                      : isSyncing || syncing > 0
                          ? 'Sync in progress'
                          : pending > 0
                              ? 'Ready to sync'
                              : 'Everything is up to date';
          final description = !online
              ? 'Your changes are stored on this device.'
              : !signedIn
                  ? 'Your records are saved locally until you sign in.'
                  : failed > 0
                      ? '$failed record${failed == 1 ? '' : 's'} failed to sync. Retry when ready.'
                      : isSyncing || syncing > 0
                          ? 'Your student records are being synchronized.'
                          : pending > 0
                              ? '$pending record${pending == 1 ? '' : 's'} waiting to sync.'
                              : 'All available changes have been synchronized.';

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(19),
                    ),
                    child: Center(
                      child: _SyncIcon(
                        color: color,
                        spinning: isSyncing,
                        icon: failed > 0
                            ? Icons.cloud_off_rounded
                            : !online || !signedIn
                                ? Icons.cloud_off_rounded
                                : isSyncing
                                    ? Icons.sync_rounded
                                    : Icons.cloud_done_rounded,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Column(
                        key: ValueKey(title),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            description,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SignInPrompt extends StatelessWidget {
  const _SignInPrompt({required this.onSignIn});

  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: ListTile(
        leading: Icon(
          Icons.lock_outline,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: const Text('Private cloud sync'),
        subtitle: const Text('Sign in to sync records and student photos.'),
        trailing: TextButton(onPressed: onSignIn, child: const Text('Sign in')),
      ),
    );
  }
}

class _SyncIcon extends StatefulWidget {
  const _SyncIcon({
    required this.icon,
    required this.color,
    required this.spinning,
  });

  final IconData icon;
  final Color color;
  final bool spinning;

  @override
  State<_SyncIcon> createState() => _SyncIconState();
}

class _SyncIconState extends State<_SyncIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    if (widget.spinning) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _SyncIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spinning && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.spinning && _controller.isAnimating) {
      _controller
        ..stop()
        ..reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: Icon(widget.icon, color: widget.color, size: 29),
    );
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard({
    required this.width,
    required this.label,
    required this.count,
    required this.color,
  });

  final double width;
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 36,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TweenAnimationBuilder<int>(
                      tween: IntTween(begin: 0, end: count),
                      duration: const Duration(milliseconds: 500),
                      builder: (_, value, __) => Text(
                        '$value',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(label, style: Theme.of(context).textTheme.bodySmall),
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

class _SyncRecordTile extends StatelessWidget {
  const _SyncRecordTile({required this.student});

  final Student student;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: StudentAvatar(student: student, radius: 24),
        title: Text(student.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${student.rollNo} · ${student.department}'),
        trailing: SyncStatusChip(student.syncStatus),
      ),
    );
  }
}

class _EmptySyncRecords extends StatelessWidget {
  const _EmptySyncRecords();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.cloud_done_outlined,
                  size: 42, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 10),
              const Text('No records to sync yet'),
            ],
          ),
        ),
      ),
    );
  }
}
