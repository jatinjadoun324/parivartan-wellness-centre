import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/parivartan_theme.dart';
import '../../../shared/widgets/state_views.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_state.dart';

/// Authenticated M1 Customer shell. Feature modules (memberships, tracker,
/// food gallery, sessions, events, recipes, rewards) arrive in M2–M5.
class CustomerHomeScreen extends ConsumerWidget {
  const CustomerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(authControllerProvider).valueOrNull;
    final profile = snapshot?.profile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PARIVARTAN'),
        actions: [
          if (snapshot?.isDualRole ?? false)
            IconButton(
              tooltip: 'Switch to Coach view',
              onPressed: () => ref
                  .read(activeWorkspaceProvider.notifier)
                  .state = MobileWorkspace.coach,
              icon: const Icon(Icons.swap_horiz),
            ),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.push(AppRoutes.profile),
            icon: const Icon(Icons.person_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ParivartanInfoCard(
              eyebrow: 'Welcome',
              title: profile?.fullName.isNotEmpty == true
                  ? profile!.fullName
                  : 'Member Workspace',
              description:
                  'Your account is active. Memberships, wellness tracking, private Food Gallery, sessions, and events will unlock in upcoming milestones.',
              accentColor: ParivartanColors.forestGreen,
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.wellness),
              icon: const Icon(Icons.self_improvement_outlined),
              label: const Text('Daily Wellness Tracker'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.foodGallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Private Food Gallery'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.sessions),
              icon: const Icon(Icons.event_available_outlined),
              label: const Text('Club Sessions & Waitlist'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.events),
              icon: const Icon(Icons.emoji_events_outlined),
              label: const Text('Events & Marathons'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.content),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Yoga Library & Recipes'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.memberships),
              icon: const Icon(Icons.card_membership_outlined),
              label: const Text('My Membership & Receipts'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.rewards),
              icon: const Icon(Icons.stars_outlined),
              label: const Text('Rewards & Participation Points'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.notifications),
              icon: const Icon(Icons.notifications_outlined),
              label: const Text('Notifications & Quiet Hours'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.branchTransfer),
              icon: const Icon(Icons.swap_horiz_outlined),
              label: const Text('Request Branch Transfer'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.privacy),
              icon: const Icon(Icons.privacy_tip_outlined),
              label: const Text('Privacy, Export & Account Deletion'),
            ),
            const SizedBox(height: 12),
            const ParivartanInfoCard(
              eyebrow: 'Privacy First',
              title: 'Protected Wellness Data',
              description:
                  'Only you and your explicitly assigned coach can view your personal progress and private meal photos.',
              accentColor: ParivartanColors.warmOrange,
            ),
          ],
        ),
      ),
    );
  }
}
