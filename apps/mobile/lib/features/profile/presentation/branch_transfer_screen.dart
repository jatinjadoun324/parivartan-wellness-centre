import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../../core/network/supabase_provider.dart';
import '../../auth/application/auth_controller.dart';
import '../../food_gallery/application/food_gallery_providers.dart';

final transferBranchesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  final client = ref.watch(supabaseClientProvider);
  final profile = ref.watch(authControllerProvider).valueOrNull?.profile;
  if (!online || client == null || profile == null) return const [];
  final rows = await client
      .from('branches')
      .select('id, name, code')
      .eq('status', 'active')
      .order('name', ascending: true);
  return (rows as List<dynamic>)
      .map((r) => r as Map<String, dynamic>)
      .where((b) => b['id'] != profile.homeBranchId)
      .toList();
});

final myTransferRequestsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!online || client == null) return const [];
  final rows = await client
      .from('branch_transfers')
      .select('id, status, reason, created_at')
      .order('created_at', ascending: false);
  return (rows as List<dynamic>).map((r) => r as Map<String, dynamic>).toList();
});

/// Customer branch transfer request screen (OD-05 Option 1).
class BranchTransferScreen extends ConsumerStatefulWidget {
  const BranchTransferScreen({super.key});

  @override
  ConsumerState<BranchTransferScreen> createState() =>
      _BranchTransferScreenState();
}

class _BranchTransferScreenState extends ConsumerState<BranchTransferScreen> {
  final _reasonController = TextEditingController();
  String? _selectedBranchId;
  bool _submitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final client = ref.read(supabaseClientProvider);
    final userId = ref.read(authControllerProvider).valueOrNull?.profile?.id;
    final reason = _reasonController.text.trim();
    if (client == null ||
        userId == null ||
        _selectedBranchId == null ||
        reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a destination branch and provide a reason.'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await client.rpc<dynamic>(
        'rpc_request_branch_transfer',
        params: {
          'p_customer_id': userId,
          'p_to_branch_id': _selectedBranchId,
          'p_reason': reason,
        },
      );
      _reasonController.clear();
      ref.invalidate(myTransferRequestsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Branch transfer request submitted.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(isDeviceOnlineProvider);
    final branchesAsync = ref.watch(transferBranchesProvider);
    final requestsAsync = ref.watch(myTransferRequestsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Branch Transfer')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Card(
              color: ParivartanColors.forestGreenTint,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Transfers require source branch review, destination branch '
                  'acceptance, and organization approval. Your wellness, payment, '
                  'and reward history stay preserved. Transfers never grant '
                  'automatic cross-branch session booking.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!online)
              const Card(
                color: ParivartanColors.warmOrangeTint,
                child: ListTile(
                  leading:
                      Icon(Icons.wifi_off, color: ParivartanColors.warmOrange),
                  title: Text('Online connection required'),
                  subtitle: Text(
                    'Branch transfer requests must be submitted online.',
                  ),
                ),
              )
            else ...[
              branchesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text('Unable to load branches: $error'),
                data: (branches) {
                  if (branches.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No other active branches available.'),
                      ),
                    );
                  }
                  _selectedBranchId ??= branches.first['id'] as String;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<String>(
                            initialValue: _selectedBranchId,
                            decoration: const InputDecoration(
                              labelText: 'Destination branch',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final b in branches)
                                DropdownMenuItem(
                                  value: b['id'] as String,
                                  child: Text('${b['name']} (${b['code']})'),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => _selectedBranchId = v),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _reasonController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Reason for transfer',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _submitting ? null : _submit,
                            child: Text(
                              _submitting
                                  ? 'Submitting…'
                                  : 'Request Branch Transfer',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                'My Transfer Requests',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              requestsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text('Unable to load requests: $error'),
                data: (rows) {
                  if (rows.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No transfer requests submitted yet.'),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final r in rows)
                        Card(
                          child: ListTile(
                            title: Text(r['reason'] as String? ?? ''),
                            trailing: Text(
                              r['status'] as String? ?? '',
                              style: const TextStyle(
                                color: ParivartanColors.forestGreen,
                                fontWeight: FontWeight.w600,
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
