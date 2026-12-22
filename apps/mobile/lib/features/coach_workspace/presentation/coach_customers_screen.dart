import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/parivartan_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../shared/widgets/state_views.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_state.dart';

/// Coach workspace displaying ONLY explicitly assigned customers (OD-04).
/// Data is filtered by PostgreSQL RLS via `v_coach_assigned_customers`.
class CoachCustomersScreen extends ConsumerWidget {
  const CoachCustomersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(authControllerProvider).valueOrNull;
    final assignedAsync = ref.watch(assignedCustomersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Assigned Customers'),
        actions: [
          if (snapshot?.isDualRole ?? false)
            IconButton(
              tooltip: 'Switch to Customer view',
              onPressed: () => ref
                  .read(activeWorkspaceProvider.notifier)
                  .state = MobileWorkspace.customer,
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
        child: assignedAsync.when(
          loading: () =>
              const ParivartanLoadingView(message: 'Loading customers…'),
          error: (error, _) => ParivartanErrorView(
            failure: mapErrorToFailure(error),
            onRetry: () => ref.invalidate(assignedCustomersProvider),
          ),
          data: (customers) {
            if (customers.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: ParivartanInfoCard(
                    eyebrow: 'Coach Workspace',
                    title: 'No Assigned Customers Yet',
                    description:
                        'You will see only customers explicitly assigned to you by your Branch Admin.',
                    accentColor: ParivartanColors.warmOrange,
                  ),
                ),
              );
            }

            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(assignedCustomersProvider);
                await ref.read(assignedCustomersProvider.future);
              },
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: customers.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final customer = customers[index];
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: ParivartanColors.forestGreenTint,
                        foregroundColor: ParivartanColors.forestGreen,
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text(customer.fullName),
                      subtitle: Text('Status: ${customer.status}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(
                        '/coach/customer/${customer.customerId}/wellness',
                        extra: {
                          'name': customer.fullName,
                          'branchId': customer.branchId,
                        },
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
