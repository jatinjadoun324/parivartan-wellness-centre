import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../../core/network/supabase_provider.dart';
import '../../../shared/widgets/state_views.dart';

/// M0 workspace placeholder screen. Customer & Coach features begin in M1+.
class BootstrapScreen extends ConsumerWidget {
  const BootstrapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('PARIVARTAN'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ParivartanInfoCard(
              eyebrow: 'Environment: ${config.environment.name}',
              title: 'Mobile Workspace Ready',
              description: config.isConfigured
                  ? 'Supabase configuration detected. Authentication and role routing will be added in Milestone M1.'
                  : 'Running in unconfigured M0 scaffold mode. Supply --dart-define-from-file=env/dev.json to connect local Supabase.',
              accentColor: ParivartanColors.forestGreen,
            ),
            const SizedBox(height: 12),
            const ParivartanInfoCard(
              eyebrow: 'Architecture',
              title: 'Android-First & iOS-Ready',
              description:
                  'Configured with Riverpod, GoRouter, Supabase Flutter SDK, strict typing, centralized error mapping, and modular feature folders.',
              accentColor: ParivartanColors.warmOrange,
            ),
          ],
        ),
      ),
    );
  }
}
