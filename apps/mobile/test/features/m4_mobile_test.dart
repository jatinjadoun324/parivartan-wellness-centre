import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/features/events/domain/event_models.dart';
import 'package:parivartan_mobile/features/events/presentation/events_screen.dart';
import 'package:parivartan_mobile/features/food_gallery/application/food_gallery_providers.dart';
import 'package:parivartan_mobile/features/sessions/domain/session_models.dart';
import 'package:parivartan_mobile/features/sessions/presentation/sessions_screen.dart';

void main() {
  test('canSelfCancelSession enforces 6-hour cutoff (OD-12)', () {
    final startsAt = DateTime.utc(2026, 12, 25, 12, 0);
    expect(
      canSelfCancelSession(
        startsAt: startsAt,
        cutoffHours: 6,
        now: DateTime.utc(2026, 12, 25, 5, 59),
      ),
      true,
    );
    expect(
      canSelfCancelSession(
        startsAt: startsAt,
        cutoffHours: 6,
        now: DateTime.utc(2026, 12, 25, 6, 1),
      ),
      false,
    );
  });

  test('SessionBookingItem tracks 2-hour offer expiry accurately', () {
    final now = DateTime.utc(2026, 12, 22, 12, 0);
    final activeOffer = SessionBookingItem(
      id: 'b-1',
      sessionId: 's-1',
      status: SessionBookingStatus.offered,
      offerExpiresAt: now.add(const Duration(minutes: 45)),
    );
    final expiredOffer = SessionBookingItem(
      id: 'b-2',
      sessionId: 's-1',
      status: SessionBookingStatus.offered,
      offerExpiresAt: now.subtract(const Duration(minutes: 1)),
    );
    expect(activeOffer.isOfferStillActive(now), true);
    expect(expiredOffer.isOfferStillActive(now), false);
  });

  test('canSelfCancelEvent enforces 48-hour cutoff (OD-11)', () {
    final startsAt = DateTime.utc(2026, 12, 30, 6, 0);
    expect(
      canSelfCancelEvent(
        startsAt: startsAt,
        cutoffHours: 48,
        now: DateTime.utc(2026, 12, 28, 5, 59),
      ),
      true,
    );
    expect(
      canSelfCancelEvent(
        startsAt: startsAt,
        cutoffHours: 48,
        now: DateTime.utc(2026, 12, 28, 6, 1),
      ),
      false,
    );
  });

  testWidgets('SessionsScreen displays OD-12 rules and offline notice', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isDeviceOnlineProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: SessionsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Max 3 upcoming confirmed'), findsOneWidget);
    expect(find.textContaining('6h cancellation cutoff'), findsOneWidget);
    expect(find.textContaining('2 hours'), findsOneWidget);
    expect(find.text('Online connection required'), findsOneWidget);
  });

  testWidgets('EventsScreen displays 48h cutoff and OD-03 Option A notice', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isDeviceOnlineProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: EventsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('48-hour self-cancellation'), findsOneWidget);
    expect(find.textContaining('OD-03 Option A'), findsOneWidget);
    expect(find.text('Online connection required'), findsOneWidget);
  });
}
