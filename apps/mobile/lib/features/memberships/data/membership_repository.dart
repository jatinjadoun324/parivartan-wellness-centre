import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/membership_models.dart';

/// Membership & payments repository.
/// Security rule (OD-01): frontend callbacks NEVER activate memberships.
/// Security rule (OD-03): NO refund methods exist.
abstract interface class MembershipRepository {
  Future<List<MembershipSummary>> fetchMyMemberships();
  Future<List<MembershipPlan>> fetchAvailablePlans();
  Future<List<PaymentReceipt>> fetchMyReceipts();

  Future<CheckoutOrder> createRazorpayOrder({
    required String planId,
    required String idempotencyKey,
    required String purpose,
    String? sourceMembershipId,
  });

  Future<String> reconcileOrder(String paymentOrderId);

  Future<void> scheduleDowngrade({
    required String membershipId,
    required String targetPlanId,
  });

  Future<void> setAutoRenewal({
    required String membershipId,
    required bool enabled,
    String? consentRef,
  });
}

class SupabaseMembershipRepository implements MembershipRepository {
  SupabaseMembershipRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<MembershipSummary>> fetchMyMemberships() async {
    final rows = await _client
        .from('memberships')
        .select()
        .order('created_at', ascending: false);
    return rows
        .map<MembershipSummary>(MembershipSummary.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<MembershipPlan>> fetchAvailablePlans() async {
    final rows = await _client
        .from('membership_plans')
        .select()
        .eq('is_active', true)
        .order('tier_rank', ascending: true);
    return rows
        .map<MembershipPlan>(MembershipPlan.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<PaymentReceipt>> fetchMyReceipts() async {
    final rows = await _client
        .from('payments')
        .select()
        .order('created_at', ascending: false);
    return rows
        .map<PaymentReceipt>(PaymentReceipt.fromJson)
        .toList(growable: false);
  }

  @override
  Future<CheckoutOrder> createRazorpayOrder({
    required String planId,
    required String idempotencyKey,
    required String purpose,
    String? sourceMembershipId,
  }) async {
    final res = await _client.functions.invoke(
      'payment-create-order',
      body: {
        'plan_id': planId,
        'idempotency_key': idempotencyKey,
        'purpose': purpose,
        'source_membership_id': sourceMembershipId,
      },
    );
    final data = res.data as Map<String, dynamic>;
    final order = data['payment_order'] as Map<String, dynamic>;
    return CheckoutOrder(
      paymentOrderId: order['id'] as String,
      providerOrderId: order['provider_order_id'] as String,
      amountMinor: (order['amount_minor'] as num).toInt(),
      publicCheckoutKey: data['public_checkout_key'] as String? ?? '',
    );
  }

  @override
  Future<String> reconcileOrder(String paymentOrderId) async {
    final res = await _client.functions.invoke(
      'payment-reconcile',
      body: {'payment_order_id': paymentOrderId},
    );
    final data = res.data as Map<String, dynamic>;
    return data['status'] as String? ?? 'pending';
  }

  @override
  Future<void> scheduleDowngrade({
    required String membershipId,
    required String targetPlanId,
  }) async {
    await _client.functions.invoke(
      'membership-schedule-downgrade',
      body: {
        'membership_id': membershipId,
        'target_plan_id': targetPlanId,
      },
    );
  }

  @override
  Future<void> setAutoRenewal({
    required String membershipId,
    required bool enabled,
    String? consentRef,
  }) async {
    await _client.functions.invoke(
      'membership-auto-renew',
      body: {
        'membership_id': membershipId,
        'enabled': enabled,
        'consent_ref': consentRef,
      },
    );
  }
}
