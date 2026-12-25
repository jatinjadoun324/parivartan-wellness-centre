import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../../core/network/supabase_provider.dart';
import '../../food_gallery/application/food_gallery_providers.dart';
import '../domain/rewards_models.dart';

final myPointLedgerProvider =
    FutureProvider.autoDispose<List<PointLedgerEntry>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!online || client == null) return const [];
  final rows = await client
      .from('point_ledger')
      .select('id, entry_type, points_delta, reason, created_at, expires_at')
      .order('created_at', ascending: false)
      .limit(50);
  return (rows as List<dynamic>)
      .map((r) => PointLedgerEntry.fromJson(r as Map<String, dynamic>))
      .toList();
});

final rewardsCatalogProvider =
    FutureProvider.autoDispose<List<RewardCatalogItem>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!online || client == null) return const [];
  final rows = await client
      .from('rewards_catalog')
      .select(
        'id, reward_type, title, description, points_cost, stock_quantity',
      )
      .eq('is_active', true)
      .order('points_cost', ascending: true);
  return (rows as List<dynamic>)
      .map((r) => RewardCatalogItem.fromJson(r as Map<String, dynamic>))
      .toList();
});

/// Rewards & Participation Points screen (OD-10: append-only ledger,
/// 30 pts/day routine cap, 12m expiry, non-transferable, non-cash).
class RewardsScreen extends ConsumerWidget {
  const RewardsScreen({super.key});

  Future<void> _redeem(
    BuildContext context,
    WidgetRef ref,
    RewardCatalogItem item,
  ) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    try {
      await client.rpc<dynamic>(
        'rpc_redeem_reward',
        params: {'p_reward_id': item.id},
      );
      ref.invalidate(myPointLedgerProvider);
      ref.invalidate(rewardsCatalogProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Redeemed "${item.title}" successfully.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(isDeviceOnlineProvider);
    final ledgerAsync = ref.watch(myPointLedgerProvider);
    final catalogAsync = ref.watch(rewardsCatalogProvider);
    final ledger = ledgerAsync.valueOrNull ?? const <PointLedgerEntry>[];
    final availablePoints = calculateAvailablePoints(ledger);

    return Scaffold(
      appBar: AppBar(title: const Text('Rewards & Points')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: ParivartanColors.forestGreenTint,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Available Balance',
                      style: TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$availablePoints pts',
                      style:
                          Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: ParivartanColors.forestGreen,
                                fontWeight: FontWeight.bold,
                              ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Routine cap: $routineDailyPointCap pts/day • '
                      'Points expire after $pointExpiryMonths months • '
                      'Non-transferable & non-cash. '
                      'Zero points are awarded for food photos, weight loss, '
                      'calorie restriction, body measurements, or extreme exercise.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (!online)
              const Card(
                color: ParivartanColors.warmOrangeTint,
                child: ListTile(
                  leading:
                      Icon(Icons.wifi_off, color: ParivartanColors.warmOrange),
                  title: Text('Online connection required'),
                  subtitle: Text(
                    'Viewing live ledger balance and redeeming rewards require connectivity.',
                  ),
                ),
              )
            else ...[
              Text(
                'Rewards Catalog',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              catalogAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text('Unable to load rewards: $error'),
                data: (items) {
                  if (items.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No rewards available right now.'),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final item in items)
                        Card(
                          child: ListTile(
                            title: Text(item.title),
                            subtitle: Text(
                              '${item.pointsCost} pts • '
                              '${item.stockQuantity == null ? 'Unlimited' : '${item.stockQuantity} left'}',
                            ),
                            trailing: ElevatedButton(
                              onPressed: item.isInStock &&
                                      availablePoints >= item.pointsCost
                                  ? () => _redeem(context, ref, item)
                                  : null,
                              child: const Text('Redeem'),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                'Points Ledger History',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ledgerAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text('Unable to load ledger: $error'),
                data: (entries) {
                  if (entries.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No point transactions yet.'),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final e in entries)
                        Card(
                          child: ListTile(
                            title: Text(e.reason),
                            subtitle: Text(e.entryType),
                            trailing: Text(
                              e.pointsDelta > 0
                                  ? '+${e.pointsDelta}'
                                  : '${e.pointsDelta}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: e.pointsDelta > 0
                                    ? ParivartanColors.forestGreen
                                    : ParivartanColors.warmOrange,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
