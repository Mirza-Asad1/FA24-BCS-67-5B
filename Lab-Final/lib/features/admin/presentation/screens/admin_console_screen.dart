import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/auth/admin_account_service.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/enums/domain_enums.dart';
import 'admin_sections.dart';

/// Responsive Admin Web Console matching the approved reference Admin screen
/// (PDF Page 2: dark forest green persistent left sidebar on desktop, drawer on
/// compact/tablet widths, ivory content canvas, role-protected Admin sign-in).
class AdminConsoleScreen extends ConsumerStatefulWidget {
  const AdminConsoleScreen({super.key});

  @override
  ConsumerState<AdminConsoleScreen> createState() => _AdminConsoleScreenState();
}

class _AdminConsoleScreenState extends ConsumerState<AdminConsoleScreen> {
  int _selectedIndex = 0;
  late final TextEditingController _emailCtrl;
  final _passwordCtrl = TextEditingController();
  String? _loginError;
  bool _signingIn = false;

  static const _navItems = [
    (Icons.dashboard_outlined, 'Dashboard'),
    (Icons.calendar_today_outlined, 'Bookings'),
    (Icons.people_outline_rounded, 'Customers'),
    (Icons.engineering_outlined, 'Providers'),
    (Icons.category_outlined, 'Categories'),
    (Icons.photo_library_outlined, 'Moderation'),
    (Icons.report_problem_outlined, 'Disputes'),
    (Icons.person_off_outlined, 'No-Shows'),
    (Icons.payments_outlined, 'Payments'),
    (Icons.tune_rounded, 'Settings'),
    (Icons.history_rounded, 'Audit Logs'),
  ];

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(
      text: ref.read(firebaseModeProvider) ? '' : 'admin@fixmate.demo',
    );
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(fixMateStoreProvider);
    final user = platform.activeUser;

    if (user == null || user.role != UserRole.admin) {
      return _buildAdminSignIn(context);
    }

    final width = MediaQuery.sizeOf(context).width;
    final useSidebar = width >= 920;
    final pageTitle = _navItems[_selectedIndex].$2;

    final sidebar = _AdminSidebar(
      selectedIndex: _selectedIndex,
      adminName: user.fullName,
      items: _navItems,
      onSelect: (i) {
        setState(() => _selectedIndex = i);
        if (!useSidebar && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      onLogout: () {
        final online = ref.read(adminAccountServiceProvider);
        if (online != null) {
          online.signOut();
        } else {
          ref.read(fixMateStoreProvider.notifier).signOut();
        }
      },
    );

    final bodyContent = switch (_selectedIndex) {
      0 => AdminOverviewSection(
          onNavigate: (i) => setState(() => _selectedIndex = i),
        ),
      1 => const AdminBookingsSection(),
      2 => const AdminUsersSection(roleFilter: UserRole.customer),
      3 => const AdminUsersSection(roleFilter: UserRole.provider),
      4 => const AdminCategoriesSection(),
      5 => const AdminModerationSection(),
      6 => const AdminDisputesSection(),
      7 => const AdminNoShowsSection(),
      8 => const AdminPaymentsSection(),
      9 => const AdminSettingsSection(),
      _ => const AdminAuditLogsSection(),
    };

    return Scaffold(
      backgroundColor: FixMatePalette.background,
      drawer: useSidebar ? null : Drawer(child: sidebar),
      body: Row(
        children: [
          if (useSidebar) SizedBox(width: 248, child: sidebar),
          Expanded(
            child: Column(
              children: [
                GlassSurface(
                  borderRadius: BorderRadius.zero,
                  blurSigma: 10,
                  padding: const EdgeInsets.symmetric(
                    horizontal: FixMateSpacing.xl,
                    vertical: FixMateSpacing.md,
                  ),
                  child: Row(
                    children: [
                      if (!useSidebar) ...[
                        Builder(
                          builder: (ctx) => IconButton(
                            onPressed: () => Scaffold.of(ctx).openDrawer(),
                            icon: const Icon(Icons.menu_rounded),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          pageTitle,
                          style: context.textTheme.headlineSmall?.copyWith(
                            color: FixMatePalette.secondary,
                          ),
                        ),
                      ),
                      FixMateStatusBadge(
                        label: ref.watch(firebaseModeProvider)
                            ? 'Online Data'
                            : 'Demo Console',
                        tone: FixMateBadgeTone.gold,
                        compact: true,
                      ),
                      const SizedBox(width: 12),
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: FixMatePalette.primarySoft,
                        child: Text(
                          user.initials,
                          style: context.textTheme.labelMedium?.copyWith(
                            color: FixMatePalette.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: bodyContent),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _signIn() async {
    final online = ref.read(adminAccountServiceProvider);
    if (online == null) {
      final res = ref
          .read(fixMateStoreProvider.notifier)
          .signIn(
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
            requiredRole: UserRole.admin,
          );
      setState(() => _loginError = res.failure?.message);
      return;
    }
    if (_signingIn) return;
    setState(() {
      _signingIn = true;
      _loginError = null;
    });
    final res = await online.signIn(
      email: _emailCtrl.text,
      password: _passwordCtrl.text,
    );
    if (!mounted) return;
    _passwordCtrl.clear();
    setState(() {
      _signingIn = false;
      _selectedIndex = 0;
      _loginError = res.failure?.message;
    });
  }

  Widget _buildAdminSignIn(BuildContext context) {
    final store = ref.read(fixMateStoreProvider.notifier);
    final online = ref.watch(firebaseModeProvider);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: FixMatePalette.heroGradient),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(FixMateSpacing.xl),
              child: FixMateCard(
                padding: const EdgeInsets.all(FixMateSpacing.xxl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FixMateBrandLockup(
                      logoSize: 40,
                      tagline: 'Admin Web Console',
                    ),
                    const SizedBox(height: FixMateSpacing.lg),
                    Text(
                      'Authorized Staff Sign-In',
                      style: context.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Admin access is isolated from Customer and Provider mobile navigation.',
                      style: context.textTheme.bodySmall,
                    ),
                    const SizedBox(height: FixMateSpacing.lg),
                    FixMateTextField(
                      label: 'Admin Email',
                      controller: _emailCtrl,
                      prefixIcon: Icons.admin_panel_settings_outlined,
                    ),
                    const SizedBox(height: FixMateSpacing.md),
                    FixMateTextField(
                      label: 'Password',
                      hintText: online ? null : 'Demo: Admin@123',
                      controller: _passwordCtrl,
                      obscureText: true,
                      prefixIcon: Icons.lock_outline_rounded,
                    ),
                    if (_loginError != null) ...[
                      const SizedBox(height: FixMateSpacing.sm),
                      Text(
                        _loginError!,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: FixMatePalette.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: FixMateSpacing.lg),
                    FixMateButton(
                      label: _signingIn ? 'Signing in...' : 'Sign In to Console',
                      size: FixMateButtonSize.lg,
                      expanded: true,
                      onPressed: _signingIn ? null : _signIn,
                    ),
                    if (!online) ...[
                      const SizedBox(height: FixMateSpacing.sm),
                      FixMateButton(
                        label: 'Enter Local Demo Admin',
                        variant: FixMateButtonVariant.secondary,
                        expanded: true,
                        onPressed: () => store.signInAsDemoRole(UserRole.admin),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({
    required this.selectedIndex,
    required this.adminName,
    required this.items,
    required this.onSelect,
    required this.onLogout,
  });

  final int selectedIndex;
  final String adminName;
  final List<(IconData, String)> items;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: FixMatePalette.heroGradient),
      child: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FixMateBrandLockup(
                  logoSize: 34,
                  compact: true,
                  darkBackground: true,
                  tagline: 'Admin Panel',
                ),
              ),
            ),
            const Divider(color: Colors.white12),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                itemCount: items.length,
                itemBuilder: (ctx, i) {
                  final (icon, label) = items[i];
                  final selected = i == selectedIndex;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Material(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: FixMateRadius.mdAll,
                      child: InkWell(
                        onTap: () => onSelect(i),
                        borderRadius: FixMateRadius.mdAll,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                icon,
                                size: 20,
                                color: selected
                                    ? FixMatePalette.accent
                                    : Colors.white70,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                label,
                                style: context.textTheme.labelLarge?.copyWith(
                                  color: selected ? Colors.white : Colors.white70,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(color: Colors.white12),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: Colors.white70),
              title: Text(
                'Logout ($adminName)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              onTap: onLogout,
            ),
          ],
        ),
      ),
    );
  }
}
