import 'package:flutter/material.dart';
import '../../state/app_state.dart';

class FilterListsScreen extends StatefulWidget {
  final AppState appState;

  const FilterListsScreen({super.key, required this.appState});

  @override
  State<FilterListsScreen> createState() => _FilterListsScreenState();
}

class _FilterListsScreenState extends State<FilterListsScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.appState.isAuthenticated && widget.appState.filterLists.isEmpty) {
      widget.appState.loadFiltersAndRules();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final theme = Theme.of(context);

    if (!state.isAuthenticated) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 12),
              const Text('Sign in on the Account screen to sync filter lists.'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => state.setNavIndex(6),
                child: const Text('Go to Account'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.isFiltersLoading && state.filterLists.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.filtersError != null && state.filterLists.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(state.filtersError!, style: TextStyle(color: theme.colorScheme.error)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: state.loadFiltersAndRules,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.filterLists.isEmpty) {
      return const Center(child: Text('No filter lists available.'));
    }

    return RefreshIndicator(
      onRefresh: state.loadFiltersAndRules,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: state.filterLists.length,
        itemBuilder: (context, index) {
          final item = state.filterLists[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: Icon(
                item.accessible ? Icons.verified_user_outlined : Icons.lock_outline,
                color: item.accessible ? theme.colorScheme.primary : theme.colorScheme.outline,
              ),
              title: Text(item.name),
              subtitle: Text(
                'Category: ${item.category} • v${item.version}\n'
                'SHA-256: ${item.checksum.length > 12 ? '${item.checksum.substring(0, 12)}...' : item.checksum}',
              ),
              isThreeLine: true,
              trailing: Chip(
                label: Text(
                  item.accessible
                      ? (item.isPremium ? 'Premium' : 'Active')
                      : 'Locked',
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
