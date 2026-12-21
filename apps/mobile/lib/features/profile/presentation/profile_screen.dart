import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../auth/application/auth_controller.dart';
import '../../wellness_tracker/data/wellness_local_store.dart';

/// Safe self-profile editor allowing ONLY columns granted to `authenticated`
/// (`full_name`, `phone`, `preferred_language`, `timezone`).
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _languageController;
  late final TextEditingController _timezoneController;
  bool _saving = false;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authControllerProvider).valueOrNull?.profile;
    _nameController = TextEditingController(text: profile?.fullName ?? '');
    _phoneController = TextEditingController(text: profile?.phone ?? '');
    _languageController =
        TextEditingController(text: profile?.preferredLanguage ?? 'en');
    _timezoneController = TextEditingController(text: profile?.timezone ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _languageController.dispose();
    _timezoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _statusMessage = null;
      _isError = false;
    });

    final failure =
        await ref.read(authControllerProvider.notifier).updateProfile(
              fullName: _nameController.text,
              phone: _phoneController.text,
              preferredLanguage: _languageController.text.trim(),
              timezone: _timezoneController.text,
            );

    if (!mounted) return;
    setState(() {
      _saving = false;
      if (failure != null) {
        _isError = true;
        _statusMessage = failure.message;
      } else {
        _isError = false;
        _statusMessage = 'Profile updated.';
      }
    });
  }

  Future<void> _confirmSignOut() async {
    final userId = ref.read(authControllerProvider).valueOrNull?.profile?.id;
    final unsynced = userId == null
        ? 0
        : await ref
            .read(wellnessLocalStoreProvider)
            .unsyncedCountForUser(userId);

    if (!mounted) return;
    if (unsynced > 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Unsynced Wellness Entries'),
          content: Text(
            'You have $unsynced unsynced wellness entry(s) on this device. '
            'Logging out will permanently erase them to protect your privacy.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Erase & Sign Out'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    await ref.read(authControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authControllerProvider).valueOrNull?.profile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: _confirmSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (profile?.email != null) ...[
              Text(
                profile!.email!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: ParivartanColors.mutedText,
                    ),
              ),
              const SizedBox(height: 16),
            ],
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => (value?.trim().isEmpty ?? true)
                        ? 'Full name is required.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _languageController,
                    decoration: const InputDecoration(
                      labelText: 'Preferred language',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _timezoneController,
                    decoration: const InputDecoration(
                      labelText: 'Timezone (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _statusMessage!,
                      style: TextStyle(
                        color: _isError
                            ? ParivartanColors.errorRed
                            : ParivartanColors.forestGreen,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Save Changes'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
