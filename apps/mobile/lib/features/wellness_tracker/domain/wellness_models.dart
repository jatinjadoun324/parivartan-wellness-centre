import 'dart:math';

/// Non-diagnostic daily wellness check-in options matching PostgreSQL enum
/// `public.wellness_checkin_status` (OD-08).
enum WellnessCheckinStatus {
  thriving('thriving', 'Thriving'),
  steady('steady', 'Steady'),
  tired('tired', 'Tired'),
  stressed('stressed', 'Stressed'),
  lowEnergy('low_energy', 'Low energy'),
  unwell('unwell', 'Unwell');

  const WellnessCheckinStatus(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static WellnessCheckinStatus? fromWire(String? value) {
    if (value == null || value.isEmpty) return null;
    for (final status in WellnessCheckinStatus.values) {
      if (status.wireValue == value) return status;
    }
    return null;
  }
}

/// Visible synchronization states required by OD-15.
enum SyncState {
  pending('pending', 'Pending sync'),
  syncing('syncing', 'Syncing…'),
  synced('synced', 'Synced'),
  failed('failed', 'Sync failed');

  const SyncState(this.wireValue, this.label);

  final String wireValue;
  final String label;
}

/// Queue entity types matching `POST /wellness-sync` & `fn_sync_wellness_batch`.
enum SyncEntityType {
  dailyLog('daily_log'),
  hydration('hydration'),
  activity('activity'),
  habit('habit'),
  habitCompletion('habit_completion');

  const SyncEntityType(this.wireValue);

  final String wireValue;
}

enum SyncOperation {
  upsert('upsert'),
  softDelete('soft_delete');

  const SyncOperation(this.wireValue);

  final String wireValue;
}

/// Generates a cryptographically random RFC 4122 UUID v4 for offline dedup.
String generateUuidV4([Random? rng]) {
  final random = rng ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int start, int end) => bytes
      .sublist(start, end)
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

/// Formats a calendar date as `YYYY-MM-DD` (never includes time/offset).
String formatLogDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime parseLogDate(String value) {
  final parts = value.split('-');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

/// OD-08 edit window: today and previous 7 calendar days are editable.
/// Older entries are read-only; future dates are disallowed.
bool isWellnessDateEditable(DateTime date, DateTime referenceToday) {
  final target = DateTime(date.year, date.month, date.day);
  final today = DateTime(
    referenceToday.year,
    referenceToday.month,
    referenceToday.day,
  );
  final diffDays = today.difference(target).inDays;
  return diffDays >= 0 && diffDays <= 7;
}

class DailyWellnessLog {
  const DailyWellnessLog({
    required this.id,
    required this.customerId,
    required this.logDate,
    this.sleepMinutes,
    this.checkinStatus,
    this.personalReflection,
    required this.clientCreatedAt,
    required this.clientUpdatedAt,
    this.syncedAt,
    this.syncState = SyncState.synced,
  });

  final String id;
  final String customerId;
  final String logDate;
  final int? sleepMinutes;
  final WellnessCheckinStatus? checkinStatus;
  final String? personalReflection;
  final DateTime clientCreatedAt;
  final DateTime clientUpdatedAt;
  final DateTime? syncedAt;
  final SyncState syncState;

  Map<String, dynamic> toPayload() => {
        'log_date': logDate,
        'sleep_minutes': sleepMinutes,
        'checkin_status': checkinStatus?.wireValue,
        'personal_reflection': personalReflection,
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'customer_id': customerId,
        'log_date': logDate,
        'sleep_minutes': sleepMinutes,
        'checkin_status': checkinStatus?.wireValue,
        'personal_reflection': personalReflection,
        'client_created_at': clientCreatedAt.toUtc().toIso8601String(),
        'client_updated_at': clientUpdatedAt.toUtc().toIso8601String(),
        'synced_at': syncedAt?.toUtc().toIso8601String(),
        'sync_state': syncState.wireValue,
      };

  factory DailyWellnessLog.fromJson(Map<String, dynamic> json) {
    return DailyWellnessLog(
      id: json['id'] as String,
      customerId: json['customer_id'] as String,
      logDate: json['log_date'] as String,
      sleepMinutes: json['sleep_minutes'] as int?,
      checkinStatus: WellnessCheckinStatus.fromWire(
        json['checkin_status'] as String?,
      ),
      personalReflection: json['personal_reflection'] as String?,
      clientCreatedAt: DateTime.parse(json['client_created_at'] as String),
      clientUpdatedAt: DateTime.parse(json['client_updated_at'] as String),
      syncedAt: json['synced_at'] != null
          ? DateTime.parse(json['synced_at'] as String)
          : null,
      syncState: SyncState.values.firstWhere(
        (s) => s.wireValue == json['sync_state'],
        orElse: () => SyncState.synced,
      ),
    );
  }
}

class HydrationEntry {
  const HydrationEntry({
    required this.id,
    required this.customerId,
    required this.logDate,
    required this.amountMl,
    required this.loggedAt,
    this.deletedAt,
    required this.clientCreatedAt,
    required this.clientUpdatedAt,
    this.syncedAt,
    this.syncState = SyncState.synced,
  });

  final String id;
  final String customerId;
  final String logDate;
  final int amountMl;
  final DateTime loggedAt;
  final DateTime? deletedAt;
  final DateTime clientCreatedAt;
  final DateTime clientUpdatedAt;
  final DateTime? syncedAt;
  final SyncState syncState;

  bool get isDeleted => deletedAt != null;

  HydrationEntry copyWith({
    DateTime? deletedAt,
    DateTime? clientUpdatedAt,
    DateTime? syncedAt,
    SyncState? syncState,
  }) {
    return HydrationEntry(
      id: id,
      customerId: customerId,
      logDate: logDate,
      amountMl: amountMl,
      loggedAt: loggedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      clientCreatedAt: clientCreatedAt,
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      syncState: syncState ?? this.syncState,
    );
  }

  Map<String, dynamic> toPayload() => {
        'log_date': logDate,
        'amount_ml': amountMl,
        'logged_at': loggedAt.toUtc().toIso8601String(),
        if (deletedAt != null)
          'deleted_at': deletedAt!.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'customer_id': customerId,
        'log_date': logDate,
        'amount_ml': amountMl,
        'logged_at': loggedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
        'client_created_at': clientCreatedAt.toUtc().toIso8601String(),
        'client_updated_at': clientUpdatedAt.toUtc().toIso8601String(),
        'synced_at': syncedAt?.toUtc().toIso8601String(),
        'sync_state': syncState.wireValue,
      };

  factory HydrationEntry.fromJson(Map<String, dynamic> json) {
    return HydrationEntry(
      id: json['id'] as String,
      customerId: json['customer_id'] as String,
      logDate: json['log_date'] as String,
      amountMl: json['amount_ml'] as int,
      loggedAt: DateTime.parse(json['logged_at'] as String),
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
      clientCreatedAt: DateTime.parse(json['client_created_at'] as String),
      clientUpdatedAt: DateTime.parse(json['client_updated_at'] as String),
      syncedAt: json['synced_at'] != null
          ? DateTime.parse(json['synced_at'] as String)
          : null,
      syncState: SyncState.values.firstWhere(
        (s) => s.wireValue == json['sync_state'],
        orElse: () => SyncState.synced,
      ),
    );
  }
}

class ActivityEntry {
  const ActivityEntry({
    required this.id,
    required this.customerId,
    required this.logDate,
    required this.activityType,
    required this.durationMinutes,
    this.stepCount,
    required this.loggedAt,
    this.deletedAt,
    required this.clientCreatedAt,
    required this.clientUpdatedAt,
    this.syncedAt,
    this.syncState = SyncState.synced,
  });

  final String id;
  final String customerId;
  final String logDate;
  final String activityType;
  final int durationMinutes;
  final int? stepCount;
  final DateTime loggedAt;
  final DateTime? deletedAt;
  final DateTime clientCreatedAt;
  final DateTime clientUpdatedAt;
  final DateTime? syncedAt;
  final SyncState syncState;

  bool get isDeleted => deletedAt != null;

  ActivityEntry copyWith({
    DateTime? deletedAt,
    DateTime? clientUpdatedAt,
    DateTime? syncedAt,
    SyncState? syncState,
  }) {
    return ActivityEntry(
      id: id,
      customerId: customerId,
      logDate: logDate,
      activityType: activityType,
      durationMinutes: durationMinutes,
      stepCount: stepCount,
      loggedAt: loggedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      clientCreatedAt: clientCreatedAt,
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      syncState: syncState ?? this.syncState,
    );
  }

  Map<String, dynamic> toPayload() => {
        'log_date': logDate,
        'activity_type': activityType,
        'duration_minutes': durationMinutes,
        'step_count': stepCount,
        'logged_at': loggedAt.toUtc().toIso8601String(),
        if (deletedAt != null)
          'deleted_at': deletedAt!.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'customer_id': customerId,
        'log_date': logDate,
        'activity_type': activityType,
        'duration_minutes': durationMinutes,
        'step_count': stepCount,
        'logged_at': loggedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
        'client_created_at': clientCreatedAt.toUtc().toIso8601String(),
        'client_updated_at': clientUpdatedAt.toUtc().toIso8601String(),
        'synced_at': syncedAt?.toUtc().toIso8601String(),
        'sync_state': syncState.wireValue,
      };

  factory ActivityEntry.fromJson(Map<String, dynamic> json) {
    return ActivityEntry(
      id: json['id'] as String,
      customerId: json['customer_id'] as String,
      logDate: json['log_date'] as String,
      activityType: json['activity_type'] as String,
      durationMinutes: json['duration_minutes'] as int,
      stepCount: json['step_count'] as int?,
      loggedAt: DateTime.parse(json['logged_at'] as String),
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
      clientCreatedAt: DateTime.parse(json['client_created_at'] as String),
      clientUpdatedAt: DateTime.parse(json['client_updated_at'] as String),
      syncedAt: json['synced_at'] != null
          ? DateTime.parse(json['synced_at'] as String)
          : null,
      syncState: SyncState.values.firstWhere(
        (s) => s.wireValue == json['sync_state'],
        orElse: () => SyncState.synced,
      ),
    );
  }
}

class WellnessHabit {
  const WellnessHabit({
    required this.id,
    required this.customerId,
    required this.title,
    this.sortOrder = 0,
    this.isArchived = false,
    required this.clientCreatedAt,
    required this.clientUpdatedAt,
  });

  final String id;
  final String customerId;
  final String title;
  final int sortOrder;
  final bool isArchived;
  final DateTime clientCreatedAt;
  final DateTime clientUpdatedAt;

  Map<String, dynamic> toPayload() => {
        'title': title,
        'sort_order': sortOrder,
        'is_archived': isArchived,
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'customer_id': customerId,
        'title': title,
        'sort_order': sortOrder,
        'is_archived': isArchived,
        'client_created_at': clientCreatedAt.toUtc().toIso8601String(),
        'client_updated_at': clientUpdatedAt.toUtc().toIso8601String(),
      };

  factory WellnessHabit.fromJson(Map<String, dynamic> json) {
    return WellnessHabit(
      id: json['id'] as String,
      customerId: json['customer_id'] as String,
      title: json['title'] as String,
      sortOrder: (json['sort_order'] as int?) ?? 0,
      isArchived: (json['is_archived'] as bool?) ?? false,
      clientCreatedAt: DateTime.parse(json['client_created_at'] as String),
      clientUpdatedAt: DateTime.parse(json['client_updated_at'] as String),
    );
  }
}

class HabitCompletion {
  const HabitCompletion({
    required this.id,
    required this.customerId,
    required this.habitId,
    required this.logDate,
    required this.isCompleted,
    required this.clientCreatedAt,
    required this.clientUpdatedAt,
    this.syncState = SyncState.synced,
  });

  final String id;
  final String customerId;
  final String habitId;
  final String logDate;
  final bool isCompleted;
  final DateTime clientCreatedAt;
  final DateTime clientUpdatedAt;
  final SyncState syncState;

  Map<String, dynamic> toPayload() => {
        'habit_id': habitId,
        'log_date': logDate,
        'is_completed': isCompleted,
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'customer_id': customerId,
        'habit_id': habitId,
        'log_date': logDate,
        'is_completed': isCompleted,
        'client_created_at': clientCreatedAt.toUtc().toIso8601String(),
        'client_updated_at': clientUpdatedAt.toUtc().toIso8601String(),
        'sync_state': syncState.wireValue,
      };

  factory HabitCompletion.fromJson(Map<String, dynamic> json) {
    return HabitCompletion(
      id: json['id'] as String,
      customerId: json['customer_id'] as String,
      habitId: json['habit_id'] as String,
      logDate: json['log_date'] as String,
      isCompleted: (json['is_completed'] as bool?) ?? false,
      clientCreatedAt: DateTime.parse(json['client_created_at'] as String),
      clientUpdatedAt: DateTime.parse(json['client_updated_at'] as String),
      syncState: SyncState.values.firstWhere(
        (s) => s.wireValue == json['sync_state'],
        orElse: () => SyncState.synced,
      ),
    );
  }
}

class DailyWellnessSummary {
  const DailyWellnessSummary({
    required this.logDate,
    required this.hydrationMl,
    required this.activityMinutes,
    this.totalSteps,
    required this.habitsCompletedCount,
    required this.habitsTotalCount,
    this.sleepMinutes,
    this.checkinStatus,
  });

  final String logDate;
  final int hydrationMl;
  final int activityMinutes;
  final int? totalSteps;
  final int habitsCompletedCount;
  final int habitsTotalCount;
  final int? sleepMinutes;
  final WellnessCheckinStatus? checkinStatus;
}

/// Pure daily aggregation mirroring PostgreSQL `v_daily_wellness_summary`.
DailyWellnessSummary computeDailySummary({
  required String logDate,
  DailyWellnessLog? log,
  required List<HydrationEntry> hydrationEntries,
  required List<ActivityEntry> activityEntries,
  required List<WellnessHabit> habits,
  required List<HabitCompletion> completions,
}) {
  final activeHydration =
      hydrationEntries.where((e) => !e.isDeleted && e.logDate == logDate);
  final activeActivity =
      activityEntries.where((e) => !e.isDeleted && e.logDate == logDate);
  final activeHabits = habits.where((h) => !h.isArchived).toList();

  var hydrationTotal = 0;
  for (final entry in activeHydration) {
    hydrationTotal += entry.amountMl;
  }

  var activityMinutes = 0;
  int? totalSteps;
  for (final entry in activeActivity) {
    activityMinutes += entry.durationMinutes;
    if (entry.stepCount != null) {
      totalSteps = (totalSteps ?? 0) + entry.stepCount!;
    }
  }

  final completedIds = completions
      .where((c) => c.logDate == logDate && c.isCompleted)
      .map((c) => c.habitId)
      .toSet();
  final completedCount =
      activeHabits.where((h) => completedIds.contains(h.id)).length;

  return DailyWellnessSummary(
    logDate: logDate,
    hydrationMl: hydrationTotal,
    activityMinutes: activityMinutes,
    totalSteps: totalSteps,
    habitsCompletedCount: completedCount,
    habitsTotalCount: activeHabits.length,
    sleepMinutes: log?.sleepMinutes,
    checkinStatus: log?.checkinStatus,
  );
}

class OfflineQueueItem {
  const OfflineQueueItem({
    required this.localId,
    required this.ownerUserId,
    required this.entityType,
    required this.operation,
    this.logDate,
    required this.payload,
    required this.clientCreatedAt,
    required this.clientUpdatedAt,
    this.syncState = SyncState.pending,
    this.retryCount = 0,
    this.lastErrorCode,
    this.lastErrorMessage,
    this.syncedAt,
  });

  final String localId;
  final String ownerUserId;
  final SyncEntityType entityType;
  final SyncOperation operation;
  final String? logDate;
  final Map<String, dynamic> payload;
  final DateTime clientCreatedAt;
  final DateTime clientUpdatedAt;
  final SyncState syncState;
  final int retryCount;
  final String? lastErrorCode;
  final String? lastErrorMessage;
  final DateTime? syncedAt;

  bool get isWindowExpired => lastErrorCode == 'WINDOW_EXPIRED';

  OfflineQueueItem copyWith({
    SyncState? syncState,
    int? retryCount,
    String? lastErrorCode,
    String? lastErrorMessage,
    DateTime? syncedAt,
    bool clearError = false,
  }) {
    return OfflineQueueItem(
      localId: localId,
      ownerUserId: ownerUserId,
      entityType: entityType,
      operation: operation,
      logDate: logDate,
      payload: payload,
      clientCreatedAt: clientCreatedAt,
      clientUpdatedAt: clientUpdatedAt,
      syncState: syncState ?? this.syncState,
      retryCount: retryCount ?? this.retryCount,
      lastErrorCode: clearError ? null : (lastErrorCode ?? this.lastErrorCode),
      lastErrorMessage:
          clearError ? null : (lastErrorMessage ?? this.lastErrorMessage),
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }

  Map<String, dynamic> toSyncApiItem() => {
        'local_id': localId,
        'entity_type': entityType.wireValue,
        'operation': operation.wireValue,
        'client_created_at': clientCreatedAt.toUtc().toIso8601String(),
        'client_updated_at': clientUpdatedAt.toUtc().toIso8601String(),
        'payload': payload,
      };
}

class WellnessSyncItemResult {
  const WellnessSyncItemResult({
    required this.localId,
    required this.status,
    required this.syncedAt,
    this.errorCode,
    this.errorMessage,
  });

  final String localId;
  final String status; // 'synced' | 'duplicate_ignored' | 'failed'
  final DateTime syncedAt;
  final String? errorCode;
  final String? errorMessage;

  bool get isSuccess => status == 'synced' || status == 'duplicate_ignored';

  factory WellnessSyncItemResult.fromJson(Map<String, dynamic> json) {
    return WellnessSyncItemResult(
      localId: json['local_id'] as String,
      status: json['status'] as String,
      syncedAt: DateTime.parse(json['synced_at'] as String),
      errorCode: json['error_code'] as String?,
      errorMessage: json['error_message'] as String?,
    );
  }
}

/// Complete user-scoped local snapshot for offline history & queue (OD-15).
class LocalWellnessSnapshot {
  const LocalWellnessSnapshot({
    required this.ownerUserId,
    this.logs = const [],
    this.hydration = const [],
    this.activity = const [],
    this.habits = const [],
    this.habitCompletions = const [],
    this.queue = const [],
  });

  final String ownerUserId;
  final List<DailyWellnessLog> logs;
  final List<HydrationEntry> hydration;
  final List<ActivityEntry> activity;
  final List<WellnessHabit> habits;
  final List<HabitCompletion> habitCompletions;
  final List<OfflineQueueItem> queue;

  int get unsyncedCount => queue
      .where((q) =>
          q.syncState == SyncState.pending || q.syncState == SyncState.failed)
      .length;

  int get pendingCount =>
      queue.where((q) => q.syncState == SyncState.pending).length;

  int get failedCount =>
      queue.where((q) => q.syncState == SyncState.failed).length;

  LocalWellnessSnapshot copyWith({
    List<DailyWellnessLog>? logs,
    List<HydrationEntry>? hydration,
    List<ActivityEntry>? activity,
    List<WellnessHabit>? habits,
    List<HabitCompletion>? habitCompletions,
    List<OfflineQueueItem>? queue,
  }) {
    return LocalWellnessSnapshot(
      ownerUserId: ownerUserId,
      logs: logs ?? this.logs,
      hydration: hydration ?? this.hydration,
      activity: activity ?? this.activity,
      habits: habits ?? this.habits,
      habitCompletions: habitCompletions ?? this.habitCompletions,
      queue: queue ?? this.queue,
    );
  }
}
