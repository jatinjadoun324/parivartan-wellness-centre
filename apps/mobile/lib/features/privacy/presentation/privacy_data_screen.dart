import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../../core/network/supabase_provider.dart';
import '../../auth/application/auth_controller.dart';
import '../../food_gallery/application/food_gallery_providers.dart';
import '../domain/privacy_models.dart';

/// DPDP Privacy, 18+ Age Eligibility, Personal Export & Account Deletion screen (OD-14, OD-17, OD-18).
class PrivacyDataScreen extends ConsumerStatefulWidget {
  const PrivacyDataScreen({super.key});

  @override
  ConsumerState<PrivacyDataScreen> createState() => _PrivacyDataScreenState();
}

class _PrivacyDataScreenState extends ConsumerState<PrivacyDataScreen> {
  String _lang = 'en';
  bool _is18Plus = false;
  bool _termsConsent = false;
  bool _wellnessConsent = false;
  bool _foodGalleryConsent = false;
  bool _promoConsent = false;
  bool _busy = false;

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _submitAgeAttestation() async {
    if (!canActivateAccountForAge(is18PlusConfirmed: _is18Plus)) {
      _showMessage(
        'Initial release is restricted to members aged 18 years or older.',
      );
      return;
    }
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    setState(() => _busy = true);
    try {
      await client.rpc<dynamic>(
        'rpc_record_18plus_attestation',
        params: {'p_is_18_plus': true},
      );
      _showMessage('18+ eligibility confirmed.');
    } catch (error) {
      _showMessage('$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestPersonalExport(String format) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    setState(() => _busy = true);
    try {
      final res = await client.functions.invoke(
        'data-export-create',
        body: {'report_type': 'self_history', 'format': format},
      );
      if (res.status >= 200 && res.status < 300) {
        _showMessage('Personal $format export generated (15-min signed link).');
      } else {
        _showMessage('Export failed (${res.status}).');
      }
    } catch (error) {
      _showMessage('$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAccountDeletion() async {
    final copy = PrivacyCopy.forLanguage(_lang);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Request Account Deletion?'),
        content: Text(copy.deletionWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ParivartanColors.errorRed,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Deactivate & Request'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    setState(() => _busy = true);
    try {
      final res = await client.functions.invoke(
        'account-deletion-request',
        body: {'reason_category': 'user_request'},
      );
      if (res.status >= 200 && res.status < 300) {
        await ref.read(authControllerProvider.notifier).signOut();
      } else {
        _showMessage('Deletion request failed (${res.status}).');
      }
    } catch (error) {
      _showMessage('$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(isDeviceOnlineProvider);
    final copy = PrivacyCopy.forLanguage(_lang);

    return Scaffold(
      appBar: AppBar(
        title: Text(copy.title),
        actions: [
          TextButton(
            onPressed: () =>
                setState(() => _lang = _lang == 'en' ? 'hi' : 'en'),
            child: Text(_lang == 'en' ? 'हिन्दी' : 'English'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!online)
              const Card(
                color: ParivartanColors.warmOrangeTint,
                child: ListTile(
                  leading:
                      Icon(Icons.wifi_off, color: ParivartanColors.warmOrange),
                  title: Text('Online connection required'),
                  subtitle: Text(
                    'Consent changes, exports, and deletion requests require connectivity.',
                  ),
                ),
              ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      copy.ageHeading,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(copy.ageNote, style: const TextStyle(fontSize: 12)),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(copy.ageLabel),
                      value: _is18Plus,
                      onChanged: (v) => setState(() => _is18Plus = v ?? false),
                    ),
                    ElevatedButton(
                      onPressed:
                          online && !_busy ? _submitAgeAttestation : null,
                      child: const Text('Confirm 18+ Eligibility'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(
                      'Unbundled Consent Preferences (DPDP Draft)',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  CheckboxListTile(
                    title: const Text('Terms & Privacy Notice'),
                    value: _termsConsent,
                    onChanged: (v) =>
                        setState(() => _termsConsent = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('Daily wellness tracking'),
                    value: _wellnessConsent,
                    onChanged: (v) =>
                        setState(() => _wellnessConsent = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text(
                      'Private Food Gallery (90-day retention, no AI training)',
                    ),
                    value: _foodGalleryConsent,
                    onChanged: (v) =>
                        setState(() => _foodGalleryConsent = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('Promotional notifications (optional)'),
                    value: _promoConsent,
                    onChanged: (v) =>
                        setState(() => _promoConsent = v ?? false),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Personal Activity Export',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Export your membership, payment, and points history. '
                      'Private meal photos are excluded.',
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: online && !_busy
                                ? () => _requestPersonalExport('json')
                                : null,
                            child: const Text('Export JSON'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: online && !_busy
                                ? () => _requestPersonalExport('csv')
                                : null,
                            child: const Text('Export CSV'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              color: const Color(0xFFFFF5F5),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Delete Account',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(color: ParivartanColors.errorRed),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      copy.deletionWarning,
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Backups expire within $backupMaxRetentionDays days unless legally held.',
                      style: TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ParivartanColors.errorRed,
                      ),
                      onPressed:
                          online && !_busy ? _confirmAccountDeletion : null,
                      child: const Text('Request Account Deletion'),
                    ),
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
