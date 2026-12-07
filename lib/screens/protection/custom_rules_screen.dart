import 'package:flutter/material.dart';
import '../../state/app_state.dart';

class CustomRulesScreen extends StatefulWidget {
  final AppState appState;

  const CustomRulesScreen({super.key, required this.appState});

  @override
  State<CustomRulesScreen> createState() => _CustomRulesScreenState();
}

class _CustomRulesScreenState extends State<CustomRulesScreen> {
  final _domainCtrl = TextEditingController();
  String _ruleType = 'block';

  @override
  void initState() {
    super.initState();
    if (widget.appState.isAuthenticated && widget.appState.customRules.isEmpty) {
      widget.appState.loadFiltersAndRules();
    }
  }

  @override
  void dispose() {
    _domainCtrl.dispose();
    super.dispose();
  }

  Future<void> _addRule() async {
    final ok = await widget.appState.addCustomRule(
      rawDomain: _domainCtrl.text,
      ruleType: _ruleType,
    );
    if (ok) {
      _domainCtrl.clear();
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
              const Text('Sign in on the Account screen to manage custom domain rules.'),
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Add Custom Domain Rule',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _domainCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Domain (e.g. ads.example.com)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'block', label: Text('Block')),
                        ButtonSegment(value: 'allow', label: Text('Allow')),
                      ],
                      selected: {_ruleType},
                      onSelectionChanged: (s) => setState(() => _ruleType = s.first),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: state.isFiltersLoading ? null : _addRule,
                      icon: const Icon(Icons.add),
                      label: const Text('Add'),
                    ),
                  ],
                ),
                if (state.filtersError != null) ...[
                  const SizedBox(height: 8),
                  Text(state.filtersError!, style: TextStyle(color: theme.colorScheme.error)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (state.isFiltersLoading && state.customRules.isEmpty)
          const Center(child: CircularProgressIndicator())
        else if (state.customRules.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No custom domain rules configured yet.'),
            ),
          )
        else
          ...state.customRules.map(
            (rule) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  rule.ruleType == 'block' ? Icons.block : Icons.check_circle_outline,
                  color: rule.ruleType == 'block'
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary,
                ),
                title: Text(rule.domain),
                subtitle: Text(rule.ruleType.toUpperCase()),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: state.isFiltersLoading
                      ? null
                      : () => state.deleteCustomRule(rule.id),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
