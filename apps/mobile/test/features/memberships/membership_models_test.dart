import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/features/memberships/domain/membership_models.dart';

void main() {
  test('formatInrFromMinor uses Indian grouping and two decimals', () {
    expect(formatInrFromMinor(0), '₹0.00');
    expect(formatInrFromMinor(199900), '₹1,999.00');
    expect(formatInrFromMinor(12345678), '₹1,23,456.78');
  });

  test('canBookSessions is strictly true only for active memberships (OD-02)',
      () {
    expect(MembershipStatus.active.canBookSessions, isTrue);
    expect(MembershipStatus.grace.canBookSessions, isFalse);
    expect(MembershipStatus.frozen.canBookSessions, isFalse);
    expect(MembershipStatus.expired.canBookSessions, isFalse);
    expect(MembershipStatus.pendingPayment.canBookSessions, isFalse);
    expect(MembershipStatus.cancelled.canBookSessions, isFalse);
  });

  test('remainingFreezeDays enforces 30-day cap', () {
    final summary = MembershipSummary(
      id: 'm1',
      planId: 'p1',
      planName: 'Basic Monthly',
      priceMinor: 199900,
      status: MembershipStatus.active,
      startsAt: DateTime.utc(2026, 12, 1),
      endsAt: DateTime.utc(2026, 12, 31),
      frozenDaysUsed: 22,
      autoRenewEnabled: false,
    );
    expect(summary.remainingFreezeDays, 8);
  });
}
