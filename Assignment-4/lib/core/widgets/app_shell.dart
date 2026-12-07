import 'package:flutter/material.dart';

import '../../features/dashboard/ui/dashboard_screen.dart';
import '../../features/settings/ui/settings_screen.dart';
import '../../features/students/ui/students_screen.dart';
import '../../features/sync/ui/sync_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  static const _screens = [
    DashboardScreen(),
    StudentsScreen(),
    SyncScreen(),
    SettingsScreen(),
  ];
  static const _destinations = [
    _Destination('Dashboard', Icons.space_dashboard_outlined,
        Icons.space_dashboard_rounded),
    _Destination('Students', Icons.school_outlined, Icons.school_rounded),
    _Destination('Sync', Icons.cloud_sync_outlined, Icons.cloud_sync_rounded),
    _Destination('Settings', Icons.tune_outlined, Icons.tune_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 800;
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (index) =>
                      setState(() => _index = index),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final item in _destinations)
                      NavigationRailDestination(
                        icon: Icon(item.icon),
                        selectedIcon: Icon(item.selectedIcon),
                        label: Text(item.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(
                    child: IndexedStack(index: _index, children: _screens)),
              ],
            ),
          );
        }
        return Scaffold(
          body: IndexedStack(index: _index, children: _screens),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (index) => setState(() => _index = index),
            destinations: [
              for (final item in _destinations)
                NavigationDestination(
                  icon: Icon(item.icon),
                  selectedIcon: Icon(item.selectedIcon),
                  label: item.label,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
