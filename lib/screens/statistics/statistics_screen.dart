import 'package:flutter/material.dart';
import '../../state/app_state.dart';

class StatisticsScreen extends StatefulWidget {
  final AppState appState;

  const StatisticsScreen({super.key, required this.appState});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.appState.isAuthenticated) {
      widget.appState.loadUsage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final theme = Theme.of(context);
    final usage = state.usage;

    return RefreshIndicator(
      onRefresh: state.loadUsage,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Local VPN Engine Counters',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.dns_outlined),
                  title: const Text('DNS Queries Processed'),
                  trailing: Text(
                    '${state.dnsQueries}',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('Blocked Locally'),
                  trailing: Text(
                    '${state.blockedQueries}',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Daily Advanced Filtering Allowance',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (!state.isAuthenticated)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('Sign in to sync your daily advanced-filtering allowance.'),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () => state.setNavIndex(6),
                      child: const Text('Go to Account'),
                    ),
                  ],
                ),
              ),
            )
          else if (state.isUsageLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (state.usageError != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(state.usageError!, style: TextStyle(color: theme.colorScheme.error)),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: state.loadUsage,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${usage.used} / ${usage.limit} advanced ops used today',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: usage.limit > 0 ? (usage.used / usage.limit).clamp(0.0, 1.0) : 0,
                    ),
                    const SizedBox(height: 8),
                    Text('Remaining: ${usage.remaining} ops'),
                    const SizedBox(height: 4),
                    Text(
                      usage.basicProtectionActive
                          ? 'Basic DNS protection: Active (continues even if quota is 0)'
                          : 'Basic DNS protection: Standby',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Privacy: AdShield never collects or stores your browsing history or queried domains.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
