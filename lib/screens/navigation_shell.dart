import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'dashboard/dashboard_screen.dart';
import 'placeholder_screen.dart';

class NavigationShell extends StatelessWidget {
  final AppState appState;

  const NavigationShell({super.key, required this.appState});

  static const List<(String, IconData)> _navItems = [
    ('Home Dashboard', Icons.dashboard_outlined),
    ('Protection Settings', Icons.security_outlined),
    ('App Management', Icons.apps_outlined),
    ('Filter Lists', Icons.filter_list_outlined),
    ('Usage Statistics', Icons.bar_chart_outlined),
    ('Subscription Plans', Icons.workspace_premium_outlined),
    ('Account', Icons.person_outline),
    ('Privacy Settings', Icons.privacy_tip_outlined),
    ('About AdShield', Icons.info_outline),
  ];

  @override
  Widget build(BuildContext context) {
    final currentIndex = appState.selectedNavIndex;
    final currentTitle = _navItems[currentIndex].$1;

    return Scaffold(
      appBar: AppBar(
        title: Text(currentTitle),
        actions: [
          IconButton(
            tooltip: 'Toggle theme',
            icon: Icon(
              appState.themeMode == ThemeMode.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            onPressed: appState.toggleTheme,
          ),
        ],
      ),
      drawer: NavigationDrawer(
        selectedIndex: currentIndex,
        onDestinationSelected: (index) {
          appState.setNavIndex(index);
          Navigator.pop(context);
        },
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(28, 16, 16, 10),
            child: Text(
              'AdShield',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          ..._navItems.map(
            (item) => NavigationDrawerDestination(
              icon: Icon(item.$2),
              label: Text(item.$1),
            ),
          ),
        ],
      ),
      body: _buildBody(currentIndex),
    );
  }

  Widget _buildBody(int index) {
    switch (index) {
      case 0:
        return DashboardScreen(appState: appState);
      case 1:
        return const PlaceholderScreen(
          title: 'Protection Settings',
          description: 'Configure DNS upstream, custom rules, and pause options (Phase 2).',
          icon: Icons.security_outlined,
        );
      case 2:
        return const PlaceholderScreen(
          title: 'App Management',
          description: 'Select apps to bypass or filter through AdShield (Phase 2).',
          icon: Icons.apps_outlined,
        );
      case 3:
        return const PlaceholderScreen(
          title: 'Filter Lists',
          description: 'Manage ad and tracker filter lists (Phase 2).',
          icon: Icons.filter_list_outlined,
        );
      case 4:
        return const PlaceholderScreen(
          title: 'Usage Statistics',
          description: 'View daily advanced-filtering allowance and local stats.',
          icon: Icons.bar_chart_outlined,
        );
      case 5:
        return const PlaceholderScreen(
          title: 'Subscription Plans',
          description: 'Compare Free, Monthly Premium, and Yearly Premium plans (Phase 5).',
          icon: Icons.workspace_premium_outlined,
        );
      case 6:
        return const PlaceholderScreen(
          title: 'Account',
          description: 'Manage your AdShield account and entitlements (Phase 4).',
          icon: Icons.person_outline,
        );
      case 7:
        return const PlaceholderScreen(
          title: 'Privacy Settings',
          description: 'Review local-only processing and privacy controls.',
          icon: Icons.privacy_tip_outlined,
        );
      case 8:
      default:
        return const PlaceholderScreen(
          title: 'About AdShield',
          description: 'AdShield (ClearNet) — Non-root Android DNS & Tracker Protection.',
          icon: Icons.info_outline,
        );
    }
  }
}
