import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/features/food_gallery/application/food_gallery_providers.dart';
import 'package:parivartan_mobile/features/notifications/domain/notification_models.dart';
import 'package:parivartan_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:parivartan_mobile/features/profile/presentation/branch_transfer_screen.dart';
import 'package:parivartan_mobile/features/rewards/domain/rewards_models.dart';
import 'package:parivartan_mobile/features/rewards/presentation/rewards_screen.dart';

void main() {
  test('calculateAvailablePoints sums append-only ledger deltas', () {
    final now = DateTime.utc(2026, 12, 25);
    final entries = [
      PointLedgerEntry(
        id: 'l-1',
        entryType: 'earn',
        pointsDelta: 20,
        reason: 'Event participation',
        createdAt: now,
      ),
      PointLedgerEntry(
        id: 'l-2',
        entryType: 'redeem',
        pointsDelta: -15,
        reason: 'Redeemed coupon',
        createdAt: now,
      ),
      PointLedgerEntry(
        id: 'l-3',
        entryType: 'reversal',
        pointsDelta: 15,
        reason: 'Unfulfilled reversal',
        createdAt: now,
      ),
    ];
    expect(calculateAvailablePoints(entries), 20);
  });

  test('NotificationPrefs defaults to 21:00-08:00 quiet hours (OD-13)', () {
    const prefs = NotificationPrefs();
    expect(prefs.quietHoursEnabled, true);
    expect(prefs.quietHoursStart, '21:00');
    expect(prefs.quietHoursEnd, '08:00');
    expect(prefs.promotionalEnabled, false);
  });

  testWidgets('RewardsScreen shows OD-10 caps and forbidden copy', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isDeviceOnlineProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: RewardsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('30 pts/day'), findsOneWidget);
    expect(find.textContaining('12 months'), findsOneWidget);
    expect(find.textContaining('Non-transferable & non-cash'), findsOneWidget);
    expect(find.textContaining('food photos'), findsOneWidget);
    expect(find.text('Online connection required'), findsOneWidget);
  });

  testWidgets('NotificationsScreen shows quiet hours & in-app inbox notice', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isDeviceOnlineProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('21:00–08:00'), findsWidgets);
    expect(find.textContaining('in-app inbox stays active'), findsOneWidget);
    expect(find.text('Online connection required'), findsOneWidget);
  });

  testWidgets('BranchTransferScreen shows OD-05 approval & history policy', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isDeviceOnlineProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: BranchTransferScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('source branch review'), findsOneWidget);
    expect(find.textContaining('cross-branch session booking'), findsOneWidget);
    expect(find.text('Online connection required'), findsOneWidget);
  });
}
