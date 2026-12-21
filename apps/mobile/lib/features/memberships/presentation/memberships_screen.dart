import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/membership_providers.dart';
import '../domain/membership_models.dart';

/// Customer membership view: status, 3-day grace booking block banner,
/// optional auto-renew consent toggle, INR plans (server-verified Razorpay
/// checkout), and immutable payment receipts. NO refund UI (OD-03).
class MembershipsScreen extends ConsumerWidget {
  const MembershipsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membershipsAsync = ref.watch(myMembershipsProvider);
    final plansAsync = ref.watch(availablePlansProvider);
    final receiptsAsync = ref.watch(myReceiptsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Membership')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(myMembershipsProvider);
            ref.invalidate(availablePlansProvider);
            ref.invalidate(myReceiptsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              membershipsAsync.when(
                loading: () => const ParivartanLoadingView(
                  message: 'Loading membership…',
                ),
                error: (error, _) => ParivartanErrorView(
                  failure: mapErrorToFailure(error),
                  onRetry: () => ref.invalidate(myMembershipsProvider),
                ),
                data: (memberships) {
                  if (memberships.isEmpty) {
                    return const ParivartanInfoCard(
                      eyebrow: 'Membership',
                      title: 'No Active Membership',
                      description:
                          'Choose an INR plan below or ask your branch admin to enroll you.',
                      accentColor: ParivartanColors.warmOrange,
                    );
                  }

                  final current = memberships.first;
                  return _CurrentMembershipCard(
                    membership: current,
                    onToggleAutoRenew: (enabled) async {
                      final repo = ref.read(membershipRepositoryProvider);
                      if (repo == null) return;
                      await repo.setAutoRenewal(
                        membershipId: current.id,
                        enabled: enabled,
                        consentRef: enabled
                            ? 'mobile-opt-in-${DateTime.now().toUtc().toIso8601String()}'
                            : null,
                      );
                      ref.invalidate(myMembershipsProvider);
                    },
                  );
                },
              ),
              const SizedBox(height: 20),
              Text(
                'Available Plans (INR)',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: ParivartanColors.charcoal,
                    ),
              ),
              const SizedBox(height: 8),
              plansAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const Text('Unable to load plans.'),
                data: (plans) => Column(
                  children: plans
                      .map(
                        (plan) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              title: Text(plan.name),
                              subtitle: Text(
                                '${plan.durationDays} days · ${formatInrFromMinor(plan.priceMinor)}',
                              ),
                              trailing: plan.isOnlinePurchasable
                                  ? const Chip(
                                      label: Text('Razorpay'),
                                      backgroundColor:
                                          ParivartanColors.forestGreenTint,
                                    )
                                  : const Chip(label: Text('Offline')),
                            ),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Payment Receipts',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: ParivartanColors.charcoal,
                    ),
              ),
              const SizedBox(height: 8),
              receiptsAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const Text('Unable to load receipts.'),
                data: (receipts) {
                  if (receipts.isEmpty) {
                    return const Text(
                      'No verified payments yet. Payments are non-refundable.',
                      style: TextStyle(color: ParivartanColors.mutedText),
                    );
                  }
                  return Column(
                    children: receipts
                        .map(
                          (receipt) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Card(
                              child: ListTile(
                                title: Text(receipt.receiptNumber),
                                subtitle: Text(
                                  receipt.invoiceNumber ??
                                      receipt.method.replaceAll('_', ' '),
                                ),
                                trailing: Text(
                                  formatInrFromMinor(receipt.amountMinor),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(growable: false),
                  );
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Note: Memberships follow a strict NO-refund policy. Online payments are activated only after server-side Razorpay verification.',
                style: TextStyle(
                  fontSize: 12,
                  color: ParivartanColors.mutedText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CurrentMembershipCard extends StatelessWidget {
  const _CurrentMembershipCard({
    required this.membership,
    required this.onToggleAutoRenew,
  });

  final MembershipSummary membership;
  final ValueChanged<bool> onToggleAutoRenew;

  @override
  Widget build(BuildContext context) {
    final isGrace = membership.status == MembershipStatus.grace;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              membership.status.displayLabel.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: isGrace
                        ? ParivartanColors.warmOrange
                        : ParivartanColors.forestGreen,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              membership.planName,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Valid until ${membership.endsAt.toLocal().toString().split(' ').first} · Freeze remaining: ${membership.remainingFreezeDays}/30 days',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: ParivartanColors.mutedText,
                  ),
            ),
            if (!membership.status.canBookSessions) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ParivartanColors.warmOrangeTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'New club session bookings are blocked until your membership is active.',
                  style: TextStyle(
                    fontSize: 13,
                    color: ParivartanColors.warmOrange,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Optional auto-renewal'),
              subtitle: const Text(
                'Requires explicit authorization; failed renewals enter 3-day grace.',
                style: TextStyle(fontSize: 12),
              ),
              value: membership.autoRenewEnabled,
              onChanged: onToggleAutoRenew,
            ),
          ],
        ),
      ),
    );
  }
}
