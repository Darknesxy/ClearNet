import 'package:flutter/material.dart';
import '../../state/app_state.dart';

class DashboardScreen extends StatelessWidget {
  final AppState appState;

  const DashboardScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isProtected = appState.isProtected;
    final isPaused = appState.protectionStatus == ProtectionStatus.paused;

    final statusLabel = isProtected
        ? 'Protection Active'
        : isPaused
            ? 'Protection Paused'
            : 'Protection Off';

    final statusColor = isProtected
        ? colors.primary
        : isPaused
            ? Colors.amber
            : colors.error;

    final isLoading = appState.isAuthLoading ||
        appState.isUsageLoading ||
        appState.isFiltersLoading;
    final errorMsg = appState.usageError ?? appState.filtersError;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (isLoading) const LinearProgressIndicator(),
        if (errorMsg != null) ...[
          Card(
            color: colors.errorContainer,
            child: ListTile(
              leading: Icon(Icons.error_outline, color: colors.onErrorContainer),
              title: Text(errorMsg, style: TextStyle(color: colors.onErrorContainer)),
              trailing: TextButton(
                onPressed: () {
                  appState.loadUsage();
                  appState.loadFiltersAndRules();
                },
                child: const Text('Retry'),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        // 1 & 2. Protection Status + ON/OFF Button
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(
                  isProtected ? Icons.shield : Icons.shield_outlined,
                  size: 56,
                  color: statusColor,
                ),
                const SizedBox(height: 12),
                Text(
                  statusLabel,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isProtected
                      ? 'Local DNS filtering ready (Phase 1 UI Preview)'
                      : 'Tap below to enable system-wide DNS protection',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: appState.toggleProtection,
                      icon: Icon(isProtected ? Icons.power_settings_new : Icons.play_arrow),
                      label: Text(isProtected ? 'Stop Protection' : 'Start Protection'),
                    ),
                    if (isProtected) ...[
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: appState.pauseProtection,
                        icon: const Icon(Icons.pause),
                        label: const Text('Pause'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 3 & 4. Current Subscription Plan + Daily Usage Allowance
        Row(
          children: [
            Expanded(
              child: _InfoCard(
                icon: Icons.workspace_premium_outlined,
                title: 'Current Plan',
                value: appState.currentUser?.isPremium == true ? 'Premium' : 'Free Plan',
                subtitle: appState.isAuthenticated
                    ? (appState.currentUser?.planId ?? 'free')
                    : 'Not signed in',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _InfoCard(
                icon: Icons.data_usage,
                title: 'Daily Allowance',
                value: appState.isAuthenticated
                    ? '${appState.usage.used} / ${appState.usage.limit} ops'
                    : 'Sign in',
                subtitle: appState.isAuthenticated
                    ? '${appState.usage.remaining} remaining'
                    : 'Basic DNS active',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 5 & 6. Filtering Statistics + Tracker Protection Status
        Row(
          children: [
            Expanded(
              child: _InfoCard(
                icon: Icons.analytics_outlined,
                title: 'DNS Queries',
                value: '${appState.dnsQueries}',
                subtitle: '${appState.blockedQueries} blocked locally',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _InfoCard(
                icon: Icons.track_changes,
                title: 'Tracker Shield',
                value: isProtected ? 'Ready' : 'Standby',
                subtitle: 'No telemetry logged',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 7 & 8. Active Filter Lists + Last Filter-List Update
        Row(
          children: [
            Expanded(
              child: _InfoCard(
                icon: Icons.filter_list,
                title: 'Active Lists',
                value: '${appState.filterLists.where((f) => f.accessible).length} Lists',
                subtitle: appState.isAuthenticated ? 'Synced with backend' : 'Local baseline',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _InfoCard(
                icon: Icons.update,
                title: 'Last Filter Update',
                value: appState.filterLists.isNotEmpty
                    ? 'v${appState.filterLists.first.version}'
                    : 'Unavailable',
                subtitle: '${appState.customRules.length} custom rules',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 9. Quick Settings
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'Quick Settings',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('Dark Theme'),
                subtitle: const Text('Switch between dark and light mode'),
                value: appState.themeMode == ThemeMode.dark,
                onChanged: (_) => appState.toggleTheme(),
              ),
              ListTile(
                leading: const Icon(Icons.tune),
                title: const Text('Protection Settings'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => appState.setNavIndex(1),
              ),
              ListTile(
                leading: const Icon(Icons.apps),
                title: const Text('App Management'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => appState.setNavIndex(2),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final String subtitle;

  const _InfoCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: theme.colorScheme.primary),
            const SizedBox(height: 10),
            Text(
              title,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
