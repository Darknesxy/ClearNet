import 'package:flutter/material.dart';

class SubscriptionScreen extends StatelessWidget {
  final VoidCallback? onRestorePurchases;

  const SubscriptionScreen({super.key, this.onRestorePurchases});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Choose Your Protection Plan',
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Basic DNS ad & tracker protection remains free even if your daily advanced allowance is reached.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        const _PlanCard(
          title: 'Free Plan',
          priceLabel: '₹0',
          features: [
            'Basic DNS ad filtering',
            'Basic tracker protection',
            'Limited daily advanced allowance',
            'Standard filter updates',
          ],
          isCurrent: true,
        ),
        const SizedBox(height: 12),
        const _PlanCard(
          title: 'Premium Monthly',
          priceLabel: 'Play Store Pricing',
          features: [
            'All advanced filter lists',
            'Higher daily advanced allowance',
            'Custom domain allow/block rules',
            'App-wise filtering controls',
          ],
        ),
        const SizedBox(height: 12),
        const _PlanCard(
          title: 'Premium Yearly',
          priceLabel: 'Play Store Pricing (Annual)',
          features: [
            'All Monthly Premium features',
            'Annual billing & renewal via Google Play',
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: onRestorePurchases ?? () {},
          icon: const Icon(Icons.restore),
          label: const Text('Restore Purchases'),
        ),
        const SizedBox(height: 12),
        Text(
          'Note: DNS-level filtering cannot block first-party ads served on the same domain as content (such as YouTube or Instagram video feeds).',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  final String title;
  final String priceLabel;
  final List<String> features;
  final bool isCurrent;

  const _PlanCard({
    required this.title,
    required this.priceLabel,
    required this.features,
    this.isCurrent = false,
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                Chip(label: Text(isCurrent ? 'Current' : priceLabel)),
              ],
            ),
            const SizedBox(height: 8),
            ...features.map(
              (f) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(f)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
