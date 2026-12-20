import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/auth_controller.dart';

/// Displayed when an authenticated account is inactive/invited or lacks
/// a mobile role (`customer` or `coach`).
class UnauthorizedMobileScreen extends ConsumerWidget {
  const UnauthorizedMobileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('PARIVARTAN')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const ParivartanInfoCard(
                eyebrow: 'Access Restricted',
                title: 'Mobile Account Not Active',
                description:
                    'Your account does not currently have an active Customer or Coach role. Please contact your branch administrator.',
                accentColor: ParivartanColors.warmOrange,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
                child: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
