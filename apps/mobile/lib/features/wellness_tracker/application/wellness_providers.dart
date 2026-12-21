import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/supabase_provider.dart';
import '../../auth/application/auth_controller.dart';
import '../data/wellness_local_store.dart';
import '../data/wellness_repository.dart';
import '../domain/wellness_models.dart';

const int _maxSyncBatchSize = 50;

final wellnessRemoteDataSourceProvider =
    Provider<WellnessRemoteDataSource?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return SupabaseWellnessRemoteDataSource(client);
});

final selectedWellnessDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

class WellnessSyncController extends AsyncNotifier<LocalWellnessSnapshot> {
  bool _syncInFlight = false;

  @override
  Future<LocalWellnessSnapshot> build() async {
    final auth = ref.watch(authControllerProvider).valueOrNull;
    final userId = auth?.profile?.id;
    if (userId == null) {
      return const LocalWellnessSnapshot(ownerUserId: '');
    }

    final store = ref.watch(wellnessLocalStoreProvider);
    return store.readForUser(userId);
  }

  Future<String?> _activeUserId() async {
    final auth = ref.read(authControllerProvider).valueOrNull;
    return auth?.profile?.id;
  }

  Future<void> refreshFromServer() async {
    final userId = await _activeUserId();
    final remote = ref.read(wellnessRemoteDataSourceProvider);
    if (userId == null || remote == null) return;

    final store = ref.read(wellnessLocalStoreProvider);
    final local = await store.readForUser(userId);
    final fromDate = formatLogDate(
      DateTime.now().subtract(const Duration(days: 30)),
    );

    try {
      final fetched = await remote.fetchRecentHistory(
        userId,
        fromDate: fromDate,
      );
      // Preserve pending/failed local queue items over server history
      final merged = fetched.copyWith(queue: local.queue);
      await store.writeForUser(userId, merged);
      state = AsyncData(merged);
    } catch (_) {
      // Remain cleanly on cached offline history (OD-15)
      state = AsyncData(local);
    }
  }

  Future<void> addHydration({
    required String logDate,
    required int amountMl,
  }) async {
    final userId = await _activeUserId();
    if (userId == null || amountMl <= 0 || amountMl > 5000) return;

    final now = DateTime.now().toUtc();
    final entry = HydrationEntry(
      id: generateUuidV4(),
      customerId: userId,
      logDate: logDate,
      amountMl: amountMl,
      loggedAt: now,
      clientCreatedAt: now,
      clientUpdatedAt: now,
      syncState: SyncState.pending,
    );

    final store = ref.read(wellnessLocalStoreProvider);
    final current = await store.readForUser(userId);
    final updated = current.copyWith(
      hydration: [...current.hydration, entry],
      queue: [
        ...current.queue,
        OfflineQueueItem(
          localId: entry.id,
          ownerUserId: userId,
          entityType: SyncEntityType.hydration,
          operation: SyncOperation.upsert,
          logDate: logDate,
          payload: entry.toPayload(),
          clientCreatedAt: now,
          clientUpdatedAt: now,
        ),
      ],
    );

    await store.writeForUser(userId, updated);
    state = AsyncData(updated);
    await syncPending();
  }

  Future<void> removeHydration(HydrationEntry entry) async {
    final userId = await _activeUserId();
    if (userId == null) return;

    final now = DateTime.now().toUtc();
    final tombstoned = entry.copyWith(
      deletedAt: now,
      clientUpdatedAt: now,
      syncState: SyncState.pending,
    );

    final store = ref.read(wellnessLocalStoreProvider);
    final current = await store.readForUser(userId);
    final updated = current.copyWith(
      hydration: current.hydration
          .map((e) => e.id == entry.id ? tombstoned : e)
          .toList(),
      queue: [
        ...current.queue,
        OfflineQueueItem(
          localId: entry.id,
          ownerUserId: userId,
          entityType: SyncEntityType.hydration,
          operation: SyncOperation.softDelete,
          logDate: entry.logDate,
          payload: tombstoned.toPayload(),
          clientCreatedAt: entry.clientCreatedAt,
          clientUpdatedAt: now,
        ),
      ],
    );

    await store.writeForUser(userId, updated);
    state = AsyncData(updated);
    await syncPending();
  }

  Future<void> addActivity({
    required String logDate,
    required String activityType,
    required int durationMinutes,
    int? stepCount,
  }) async {
    final userId = await _activeUserId();
    final trimmed = activityType.trim();
    if (userId == null || trimmed.isEmpty || durationMinutes <= 0) return;

    final now = DateTime.now().toUtc();
    final entry = ActivityEntry(
      id: generateUuidV4(),
      customerId: userId,
      logDate: logDate,
      activityType: trimmed,
      durationMinutes: durationMinutes,
      stepCount: stepCount,
      loggedAt: now,
      clientCreatedAt: now,
      clientUpdatedAt: now,
      syncState: SyncState.pending,
    );

    final store = ref.read(wellnessLocalStoreProvider);
    final current = await store.readForUser(userId);
    final updated = current.copyWith(
      activity: [...current.activity, entry],
      queue: [
        ...current.queue,
        OfflineQueueItem(
          localId: entry.id,
          ownerUserId: userId,
          entityType: SyncEntityType.activity,
          operation: SyncOperation.upsert,
          logDate: logDate,
          payload: entry.toPayload(),
          clientCreatedAt: now,
          clientUpdatedAt: now,
        ),
      ],
    );

    await store.writeForUser(userId, updated);
    state = AsyncData(updated);
    await syncPending();
  }

  Future<void> upsertDailyLog({
    required String logDate,
    int? sleepMinutes,
    WellnessCheckinStatus? checkinStatus,
    String? personalReflection,
  }) async {
    final userId = await _activeUserId();
    if (userId == null) return;

    final now = DateTime.now().toUtc();
    final store = ref.read(wellnessLocalStoreProvider);
    final current = await store.readForUser(userId);
    final existing =
        current.logs.where((l) => l.logDate == logDate).firstOrNull;

    final entry = DailyWellnessLog(
      id: existing?.id ?? generateUuidV4(),
      customerId: userId,
      logDate: logDate,
      sleepMinutes: sleepMinutes ?? existing?.sleepMinutes,
      checkinStatus: checkinStatus ?? existing?.checkinStatus,
      personalReflection: personalReflection ?? existing?.personalReflection,
      clientCreatedAt: existing?.clientCreatedAt ?? now,
      clientUpdatedAt: now,
      syncState: SyncState.pending,
    );

    final nextLogs = [
      ...current.logs.where((l) => l.logDate != logDate),
      entry,
    ];

    final updated = current.copyWith(
      logs: nextLogs,
      queue: [
        ...current.queue,
        OfflineQueueItem(
          localId: entry.id,
          ownerUserId: userId,
          entityType: SyncEntityType.dailyLog,
          operation: SyncOperation.upsert,
          logDate: logDate,
          payload: entry.toPayload(),
          clientCreatedAt: entry.clientCreatedAt,
          clientUpdatedAt: now,
        ),
      ],
    );

    await store.writeForUser(userId, updated);
    state = AsyncData(updated);
    await syncPending();
  }

  Future<void> addHabit(String title) async {
    final userId = await _activeUserId();
    final trimmed = title.trim();
    if (userId == null || trimmed.isEmpty) return;

    final now = DateTime.now().toUtc();
    final store = ref.read(wellnessLocalStoreProvider);
    final current = await store.readForUser(userId);

    final habit = WellnessHabit(
      id: generateUuidV4(),
      customerId: userId,
      title: trimmed,
      sortOrder: current.habits.length,
      clientCreatedAt: now,
      clientUpdatedAt: now,
    );

    final updated = current.copyWith(
      habits: [...current.habits, habit],
      queue: [
        ...current.queue,
        OfflineQueueItem(
          localId: habit.id,
          ownerUserId: userId,
          entityType: SyncEntityType.habit,
          operation: SyncOperation.upsert,
          payload: habit.toPayload(),
          clientCreatedAt: now,
          clientUpdatedAt: now,
        ),
      ],
    );

    await store.writeForUser(userId, updated);
    state = AsyncData(updated);
    await syncPending();
  }

  Future<void> toggleHabitCompletion({
    required WellnessHabit habit,
    required String logDate,
    required bool isCompleted,
  }) async {
    final userId = await _activeUserId();
    if (userId == null) return;

    final now = DateTime.now().toUtc();
    final store = ref.read(wellnessLocalStoreProvider);
    final current = await store.readForUser(userId);
    final existing = current.habitCompletions
        .where((c) => c.habitId == habit.id && c.logDate == logDate)
        .firstOrNull;

    final completion = HabitCompletion(
      id: existing?.id ?? generateUuidV4(),
      customerId: userId,
      habitId: habit.id,
      logDate: logDate,
      isCompleted: isCompleted,
      clientCreatedAt: existing?.clientCreatedAt ?? now,
      clientUpdatedAt: now,
      syncState: SyncState.pending,
    );

    final nextCompletions = [
      ...current.habitCompletions
          .where((c) => !(c.habitId == habit.id && c.logDate == logDate)),
      completion,
    ];

    final updated = current.copyWith(
      habitCompletions: nextCompletions,
      queue: [
        ...current.queue,
        OfflineQueueItem(
          localId: completion.id,
          ownerUserId: userId,
          entityType: SyncEntityType.habitCompletion,
          operation: SyncOperation.upsert,
          logDate: logDate,
          payload: completion.toPayload(),
          clientCreatedAt: completion.clientCreatedAt,
          clientUpdatedAt: now,
        ),
      ],
    );

    await store.writeForUser(userId, updated);
    state = AsyncData(updated);
    await syncPending();
  }

  /// Dispatches pending / retryable failed queue entries in single-flight
  /// batches of up to 50 items to `POST /wellness-sync`.
  Future<void> syncPending() async {
    if (_syncInFlight) return;
    final userId = await _activeUserId();
    final remote = ref.read(wellnessRemoteDataSourceProvider);
    if (userId == null || remote == null) return;

    _syncInFlight = true;
    final store = ref.read(wellnessLocalStoreProvider);
    try {
      var current = await store.readForUser(userId);
      final batch = current.queue
          .where(
            (q) =>
                q.syncState == SyncState.pending ||
                (q.syncState == SyncState.failed && !q.isWindowExpired),
          )
          .take(_maxSyncBatchSize)
          .toList();

      if (batch.isEmpty) return;

      final batchIds = batch.map((e) => e.localId).toSet();
      current = current.copyWith(
        queue: current.queue
            .map(
              (q) => batchIds.contains(q.localId)
                  ? q.copyWith(syncState: SyncState.syncing)
                  : q,
            )
            .toList(),
      );
      await store.writeForUser(userId, current);
      state = AsyncData(current);

      final results = await remote.syncBatch(batch);
      final byId = {for (final r in results) r.localId: r};

      final remainingQueue = <OfflineQueueItem>[];
      for (final item in current.queue) {
        final res = byId[item.localId];
        if (res == null) {
          remainingQueue.add(item);
          continue;
        }
        if (res.isSuccess) {
          // Prune synced mutation from queue; history snapshot stays cached
          continue;
        }
        remainingQueue.add(
          item.copyWith(
            syncState: SyncState.failed,
            retryCount: item.retryCount + 1,
            lastErrorCode: res.errorCode ?? 'VALIDATION_ERROR',
            lastErrorMessage: res.errorMessage ?? 'Could not sync entry.',
          ),
        );
      }

      final nextSnapshot = current.copyWith(queue: remainingQueue);
      await store.writeForUser(userId, nextSnapshot);
      state = AsyncData(nextSnapshot);
    } catch (_) {
      final current = await store.readForUser(userId);
      final reverted = current.copyWith(
        queue: current.queue
            .map(
              (q) => q.syncState == SyncState.syncing
                  ? q.copyWith(
                      syncState: SyncState.failed,
                      retryCount: q.retryCount + 1,
                      lastErrorCode: 'NETWORK_ERROR',
                      lastErrorMessage: 'Saved on device — will retry online.',
                    )
                  : q,
            )
            .toList(),
      );
      await store.writeForUser(userId, reverted);
      state = AsyncData(reverted);
    } finally {
      _syncInFlight = false;
    }
  }

  Future<void> dismissFailedItem(String localId) async {
    final userId = await _activeUserId();
    if (userId == null) return;
    final store = ref.read(wellnessLocalStoreProvider);
    final current = await store.readForUser(userId);
    final updated = current.copyWith(
      queue: current.queue.where((q) => q.localId != localId).toList(),
    );
    await store.writeForUser(userId, updated);
    state = AsyncData(updated);
  }

  /// Wipes all cached wellness history & pending queue for the current user.
  Future<void> wipeOnLogout(String userId) async {
    final store = ref.read(wellnessLocalStoreProvider);
    await store.wipeUser(userId);
    state = const AsyncData(LocalWellnessSnapshot(ownerUserId: ''));
  }
}

final wellnessSyncControllerProvider =
    AsyncNotifierProvider<WellnessSyncController, LocalWellnessSnapshot>(
  WellnessSyncController.new,
);
