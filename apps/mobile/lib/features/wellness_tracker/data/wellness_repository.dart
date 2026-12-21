import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/wellness_models.dart';

/// Remote contract for Daily Wellness history & `POST /wellness-sync` (OD-15).
abstract interface class WellnessRemoteDataSource {
  Future<LocalWellnessSnapshot> fetchRecentHistory(
    String customerId, {
    required String fromDate,
  });

  Future<List<WellnessSyncItemResult>> syncBatch(
    List<OfflineQueueItem> batch,
  );
}

class SupabaseWellnessRemoteDataSource implements WellnessRemoteDataSource {
  const SupabaseWellnessRemoteDataSource(this._client);

  final SupabaseClient _client;

  @override
  Future<LocalWellnessSnapshot> fetchRecentHistory(
    String customerId, {
    required String fromDate,
  }) async {
    final results = await Future.wait([
      _client
          .from('daily_wellness_logs')
          .select()
          .eq('customer_id', customerId)
          .gte('log_date', fromDate)
          .order('log_date', ascending: false),
      _client
          .from('wellness_hydration_entries')
          .select()
          .eq('customer_id', customerId)
          .gte('log_date', fromDate)
          .isFilter('deleted_at', null)
          .order('logged_at', ascending: true),
      _client
          .from('wellness_activity_entries')
          .select()
          .eq('customer_id', customerId)
          .gte('log_date', fromDate)
          .isFilter('deleted_at', null)
          .order('logged_at', ascending: true),
      _client
          .from('wellness_habits')
          .select()
          .eq('customer_id', customerId)
          .eq('is_archived', false)
          .order('sort_order', ascending: true),
      _client
          .from('wellness_habit_completions')
          .select()
          .eq('customer_id', customerId)
          .gte('log_date', fromDate),
    ]);

    return LocalWellnessSnapshot(
      ownerUserId: customerId,
      logs: (results[0] as List<dynamic>)
          .map((e) => DailyWellnessLog.fromJson(e as Map<String, dynamic>))
          .toList(),
      hydration: (results[1] as List<dynamic>)
          .map((e) => HydrationEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      activity: (results[2] as List<dynamic>)
          .map((e) => ActivityEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      habits: (results[3] as List<dynamic>)
          .map((e) => WellnessHabit.fromJson(e as Map<String, dynamic>))
          .toList(),
      habitCompletions: (results[4] as List<dynamic>)
          .map((e) => HabitCompletion.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  @override
  Future<List<WellnessSyncItemResult>> syncBatch(
    List<OfflineQueueItem> batch,
  ) async {
    final response = await _client.functions.invoke(
      'wellness-sync',
      body: {
        'items': batch.map((e) => e.toSyncApiItem()).toList(),
      },
    );

    if (response.status < 200 || response.status >= 300) {
      throw Exception('Sync failed with HTTP ${response.status}.');
    }

    final data = response.data as Map<String, dynamic>;
    final rawResults = (data['results'] as List<dynamic>? ?? const []);
    return rawResults
        .map(
          (r) => WellnessSyncItemResult.fromJson(r as Map<String, dynamic>),
        )
        .toList();
  }
}
