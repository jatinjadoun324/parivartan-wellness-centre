/// INR minor-unit (paise) display helper matching web `formatInrFromMinor`.
String formatInrFromMinor(int amountMinor) {
  final negative = amountMinor < 0;
  final abs = amountMinor.abs();
  final rupees = abs ~/ 100;
  final paise = (abs % 100).toString().padLeft(2, '0');
  final digits = rupees.toString();
  final formatted = _formatIndianGrouping(digits);
  return '${negative ? '-' : ''}₹$formatted.$paise';
}

String _formatIndianGrouping(String digits) {
  if (digits.length <= 3) return digits;
  final lastThree = digits.substring(digits.length - 3);
  final rest = digits.substring(0, digits.length - 3);
  final buf = StringBuffer();
  for (var i = 0; i < rest.length; i++) {
    buf.write(rest[i]);
    final remaining = rest.length - i - 1;
    if (remaining > 0 && remaining % 2 == 0) {
      buf.write(',');
    }
  }
  buf.write(',');
  buf.write(lastThree);
  return buf.toString();
}

enum MembershipStatus {
  pendingPayment,
  active,
  grace,
  frozen,
  expired,
  cancelled;

  static MembershipStatus fromDb(String? raw) {
    return switch (raw) {
      'pending_payment' => MembershipStatus.pendingPayment,
      'active' => MembershipStatus.active,
      'grace' => MembershipStatus.grace,
      'frozen' => MembershipStatus.frozen,
      'expired' => MembershipStatus.expired,
      _ => MembershipStatus.cancelled,
    };
  }

  /// Mirrors backend `app_private.can_book_session()` (OD-02).
  /// Strictly false during grace, frozen, expired, pending, or cancelled.
  bool get canBookSessions => this == MembershipStatus.active;

  String get displayLabel => switch (this) {
        MembershipStatus.pendingPayment => 'Confirming payment',
        MembershipStatus.active => 'Active',
        MembershipStatus.grace => 'Grace period (3 days)',
        MembershipStatus.frozen => 'Frozen',
        MembershipStatus.expired => 'Expired',
        MembershipStatus.cancelled => 'Cancelled',
      };
}

class MembershipPlan {
  const MembershipPlan({
    required this.id,
    required this.code,
    required this.name,
    required this.durationDays,
    required this.priceMinor,
    required this.tierRank,
    required this.isOnlinePurchasable,
    this.branchId,
  });

  final String id;
  final String? branchId;
  final String code;
  final String name;
  final int durationDays;
  final int priceMinor;
  final int tierRank;
  final bool isOnlinePurchasable;

  factory MembershipPlan.fromJson(Map<String, dynamic> json) {
    return MembershipPlan(
      id: json['id'] as String,
      branchId: json['branch_id'] as String?,
      code: json['code'] as String,
      name: json['name'] as String,
      durationDays: json['duration_days'] as int,
      priceMinor: (json['price_minor'] as num).toInt(),
      tierRank: json['tier_rank'] as int? ?? 1,
      isOnlinePurchasable: json['is_online_purchasable'] as bool? ?? false,
    );
  }
}

class MembershipSummary {
  const MembershipSummary({
    required this.id,
    required this.planId,
    required this.planName,
    required this.priceMinor,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    required this.frozenDaysUsed,
    required this.autoRenewEnabled,
    this.graceEndsAt,
    this.scheduledPlanId,
  });

  final String id;
  final String planId;
  final String planName;
  final int priceMinor;
  final MembershipStatus status;
  final DateTime startsAt;
  final DateTime endsAt;
  final DateTime? graceEndsAt;
  final int frozenDaysUsed;
  final String? scheduledPlanId;
  final bool autoRenewEnabled;

  int get remainingFreezeDays => (30 - frozenDaysUsed).clamp(0, 30);

  factory MembershipSummary.fromJson(Map<String, dynamic> json) {
    return MembershipSummary(
      id: json['id'] as String,
      planId: json['plan_id'] as String,
      planName: json['plan_name_snapshot'] as String? ?? 'Membership',
      priceMinor: (json['price_minor_snapshot'] as num?)?.toInt() ?? 0,
      status: MembershipStatus.fromDb(json['status'] as String?),
      startsAt: DateTime.parse(json['starts_at'] as String),
      endsAt: DateTime.parse(json['ends_at'] as String),
      graceEndsAt: json['grace_ends_at'] != null
          ? DateTime.parse(json['grace_ends_at'] as String)
          : null,
      frozenDaysUsed: json['frozen_days_used'] as int? ?? 0,
      scheduledPlanId: json['scheduled_plan_id'] as String?,
      autoRenewEnabled: json['auto_renew_enabled'] as bool? ?? false,
    );
  }
}

class PaymentReceipt {
  const PaymentReceipt({
    required this.id,
    required this.receiptNumber,
    required this.documentType,
    required this.method,
    required this.subtotalMinor,
    required this.taxMinor,
    required this.amountMinor,
    required this.verifiedAt,
    this.invoiceNumber,
  });

  final String id;
  final String receiptNumber;
  final String? invoiceNumber;
  final String documentType;
  final String method;
  final int subtotalMinor;
  final int taxMinor;
  final int amountMinor;
  final DateTime verifiedAt;

  factory PaymentReceipt.fromJson(Map<String, dynamic> json) {
    return PaymentReceipt(
      id: json['id'] as String,
      receiptNumber: json['receipt_number'] as String,
      invoiceNumber: json['invoice_number'] as String?,
      documentType: json['document_type'] as String? ?? 'payment_receipt',
      method: json['method'] as String? ?? 'online_gateway',
      subtotalMinor: (json['subtotal_minor'] as num?)?.toInt() ?? 0,
      taxMinor: (json['tax_minor'] as num?)?.toInt() ?? 0,
      amountMinor: (json['amount_minor'] as num?)?.toInt() ?? 0,
      verifiedAt: DateTime.parse(json['verified_at'] as String),
    );
  }
}

class CheckoutOrder {
  const CheckoutOrder({
    required this.paymentOrderId,
    required this.providerOrderId,
    required this.amountMinor,
    required this.publicCheckoutKey,
  });

  final String paymentOrderId;
  final String providerOrderId;
  final int amountMinor;
  final String publicCheckoutKey;
}
