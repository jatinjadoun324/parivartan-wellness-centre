import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/features/memberships/application/membership_providers.dart';
import 'package:parivartan_mobile/features/memberships/domain/membership_models.dart';
import 'package:parivartan_mobile/features/memberships/presentation/memberships_screen.dart';

void main() {
  testWidgets(
      'grace membership shows booking-blocked warning and auto-renew defaults off',
      (tester) async {
    final graceMembership = MembershipSummary(
      id: 'm1',
      planId: 'p1',
      planName: 'Basic Monthly',
      priceMinor: 199900,
      status: MembershipStatus.grace,
      startsAt: DateTime.utc(2026, 11, 1),
      endsAt: DateTime.utc(2026, 12, 1),
      graceEndsAt: DateTime.utc(2026, 12, 4),
      frozenDaysUsed: 5,
      autoRenewEnabled: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          myMembershipsProvider.overrideWith((ref) async => [graceMembership]),
          availablePlansProvider.overrideWith((ref) async => const []),
          myReceiptsProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: MembershipsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('GRACE PERIOD (3 DAYS)'), findsOneWidget);
    expect(
      find.text(
        'New club session bookings are blocked until your membership is active.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('25/30 days'), findsOneWidget);
    final switchWidget = tester.widget<Switch>(find.byType(Switch));
    expect(switchWidget.value, isFalse);
  });
}
