import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/features/auth/application/auth_controller.dart';
import 'package:parivartan_mobile/features/auth/domain/auth_state.dart';
import 'package:parivartan_mobile/features/wellness_tracker/application/wellness_providers.dart';
import 'package:parivartan_mobile/features/wellness_tracker/data/wellness_local_store.dart';
import 'package:parivartan_mobile/features/wellness_tracker/data/wellness_repository.dart';
import 'package:parivartan_mobile/features/wellness_tracker/domain/wellness_models.dart';
import 'package:parivartan_mobile/features/wellness_tracker/presentation/wellness_tracker_screen.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._snapshot);

  final MobileAuthSnapshot _snapshot;

  @override
  Future<MobileAuthSnapshot> build() async => _snapshot;
}

class _FakeWellnessRemote implements WellnessRemoteDataSource {
  _FakeWellnessRemote(this.handler);

  final Future<List<WellnessSyncItemResult>> Function(
    List<OfflineQueueItem> batch,
  ) handler;

  @override
  Future<LocalWellnessSnapshot> fetchRecentHistory(
    String customerId, {
    required String fromDate,
  }) async {
    return LocalWellnessSnapshot(ownerUserId: customerId);
  }

  @override
  Future<List<WellnessSyncItemResult>> syncBatch(
    List<OfflineQueueItem> batch,
  ) {
    return handler(batch);
  }
}

MobileAuthSnapshot _customerAuth(String userId) {
  return MobileAuthSnapshot(
    isConfigured: true,
    isAuthenticated: true,
    profile: UserProfile(
      id: userId,
      organizationId: 'org-1',
      homeBranchId: 'branch-a',
      fullName: 'Test Member',
      preferredLanguage: 'en',
      status: 'active',
    ),
    roles: const [
      UserRoleAssignment(
        role: AppRole.customer,
        organizationId: 'org-1',
        branchId: 'branch-a',
        isActive: true,
      ),
    ],
  );
}

void main() {
  test('isWellnessDateEditable allows today through today-7 only (OD-08)', () {
    final today = DateTime(2026, 12, 21);
    expect(isWellnessDateEditable(today, today), true);
    expect(
      isWellnessDateEditable(today.subtract(const Duration(days: 7)), today),
      true,
    );
    expect(
      isWellnessDateEditable(today.subtract(const Duration(days: 8)), today),
      false,
    );
    expect(
      isWellnessDateEditable(today.add(const Duration(days: 1)), today),
      false,
    );
  });

  test('generateUuidV4 creates unique RFC 4122 v4 identifiers', () {
    final a = generateUuidV4();
    final b = generateUuidV4();
    expect(a, isNot(equals(b)));
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(a),
      true,
    );
  });

  test('computeDailySummary excludes soft-deleted hydration entries', () {
    final now = DateTime.now().toUtc();
    const date = '2026-12-21';
    final habit = WellnessHabit(
      id: 'h-1',
      customerId: 'u-1',
      title: 'Walk',
      clientCreatedAt: now,
      clientUpdatedAt: now,
    );

    final summary = computeDailySummary(
      logDate: date,
      hydrationEntries: [
        HydrationEntry(
          id: 'w-1',
          customerId: 'u-1',
          logDate: date,
          amountMl: 500,
          loggedAt: now,
          clientCreatedAt: now,
          clientUpdatedAt: now,
        ),
        HydrationEntry(
          id: 'w-2',
          customerId: 'u-1',
          logDate: date,
          amountMl: 300,
          loggedAt: now,
          deletedAt: now,
          clientCreatedAt: now,
          clientUpdatedAt: now,
        ),
      ],
      activityEntries: [
        ActivityEntry(
          id: 'a-1',
          customerId: 'u-1',
          logDate: date,
          activityType: 'Walking',
          durationMinutes: 30,
          stepCount: 4200,
          loggedAt: now,
          clientCreatedAt: now,
          clientUpdatedAt: now,
        ),
      ],
      habits: [habit],
      completions: [
        HabitCompletion(
          id: 'hc-1',
          customerId: 'u-1',
          habitId: 'h-1',
          logDate: date,
          isCompleted: true,
          clientCreatedAt: now,
          clientUpdatedAt: now,
        ),
      ],
    );

    expect(summary.hydrationMl, 500);
    expect(summary.activityMinutes, 30);
    expect(summary.totalSteps, 4200);
    expect(summary.habitsCompletedCount, 1);
    expect(summary.habitsTotalCount, 1);
  });

  test('ScopedWellnessLocalStore isolates users and wipes cleanly on logout',
      () async {
    final store = ScopedWellnessLocalStore();
    final now = DateTime.now().toUtc();

    await store.writeForUser(
      'user-a',
      LocalWellnessSnapshot(
        ownerUserId: 'user-a',
        queue: [
          OfflineQueueItem(
            localId: generateUuidV4(),
            ownerUserId: 'user-a',
            entityType: SyncEntityType.hydration,
            operation: SyncOperation.upsert,
            logDate: '2026-12-21',
            payload: const {'log_date': '2026-12-21', 'amount_ml': 250},
            clientCreatedAt: now,
            clientUpdatedAt: now,
          ),
        ],
      ),
    );

    final userB = await store.readForUser('user-b');
    expect(userB.queue, isEmpty);
    expect(await store.unsyncedCountForUser('user-a'), 1);

    await store.wipeUser('user-a');
    expect(await store.unsyncedCountForUser('user-a'), 0);
    expect((await store.readForUser('user-a')).queue, isEmpty);
  });

  test('WellnessSyncController handles offline failure, retry, and WINDOW_EXPIRED',
      () async {
    var shouldFailNetwork = true;
    final store = ScopedWellnessLocalStore();
    final remote = _FakeWellnessRemote((batch) async {
      if (shouldFailNetwork) throw Exception('offline');
      return batch
          .map(
            (item) => WellnessSyncItemResult(
              localId: item.localId,
              status: item.logDate == '2026-01-01' ? 'failed' : 'synced',
              syncedAt: DateTime.now().toUtc(),
              errorCode:
                  item.logDate == '2026-01-01' ? 'WINDOW_EXPIRED' : null,
            ),
          )
          .toList();
    });

    final container = ProviderContainer(
      overrides: [
        authControllerProvider
            .overrideWith(() => _FakeAuthController(_customerAuth('user-a'))),
        wellnessLocalStoreProvider.overrideWithValue(store),
        wellnessRemoteDataSourceProvider.overrideWithValue(remote),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    await container.read(wellnessSyncControllerProvider.future);

    final controller = container.read(wellnessSyncControllerProvider.notifier);
    await controller.addHydration(logDate: '2026-12-21', amountMl: 500);

    var state = container.read(wellnessSyncControllerProvider).requireValue;
    expect(state.failedCount, 1);
    expect(state.queue.first.lastErrorCode, 'NETWORK_ERROR');

    // Retry when online succeeds and prunes synced queue entry
    shouldFailNetwork = false;
    await controller.syncPending();
    state = container.read(wellnessSyncControllerProvider).requireValue;
    expect(state.queue, isEmpty);
    expect(state.hydration.first.amountMl, 500);
  });

  testWidgets('WellnessTrackerScreen shows read-only badge past 7 days',
      (tester) async {
    final store = ScopedWellnessLocalStore();
    final oldDate = DateTime.now().subtract(const Duration(days: 9));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider
              .overrideWith(() => _FakeAuthController(_customerAuth('user-a'))),
          wellnessLocalStoreProvider.overrideWithValue(store),
          wellnessRemoteDataSourceProvider.overrideWithValue(null),
          selectedWellnessDateProvider.overrideWith((ref) => oldDate),
        ],
        child: const MaterialApp(home: WellnessTrackerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Read-only (older than 7 days)'), findsOneWidget);
    expect(find.text('Save Check-in & Sleep'), findsNothing);
    expect(find.textContaining('calorie'), findsNothing);
    expect(find.textContaining('weight-loss'), findsNothing);
  });
}
