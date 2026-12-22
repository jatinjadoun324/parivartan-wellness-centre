import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/food_gallery_models.dart';

/// Repository contract for online-only Private Food Gallery & Coach Feedback
/// operations (OD-04, OD-09, OD-15).
abstract interface class FoodGalleryRepository {
  Future<List<FoodGalleryEntry>> fetchEntriesForCustomer(String customerId);

  Future<List<CoachFeedbackItem>> fetchFeedbackForCustomer(String customerId);

  Future<List<CoachCustomerWellnessRow>> fetchCoachWellnessSummaries(
    String customerId,
  );

  Future<SignedPhotoView> createSignedViewUrl(String entryId);

  Future<void> deleteFoodPhoto(String entryId);

  Future<void> markFeedbackRead(String feedbackId);

  Future<void> sendCoachFeedback({
    required String organizationId,
    required String branchId,
    required String customerId,
    required String coachId,
    required CoachFeedbackType type,
    required String message,
    String? foodEntryId,
    String? wellnessLogId,
  });
}

class SupabaseFoodGalleryRepository implements FoodGalleryRepository {
  const SupabaseFoodGalleryRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<FoodGalleryEntry>> fetchEntriesForCustomer(
    String customerId,
  ) async {
    final rows = await _client
        .from('food_gallery_entries')
        .select(
          'id, customer_id, meal_type, photo_date, upload_status, '
          'declared_mime_type, verified_mime_type, file_size_bytes, caption, '
          'rejection_reason, expires_at, created_at',
        )
        .eq('customer_id', customerId)
        .neq('upload_status', 'deleted')
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((r) => FoodGalleryEntry.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<CoachFeedbackItem>> fetchFeedbackForCustomer(
    String customerId,
  ) async {
    final rows = await _client
        .from('coach_feedback')
        .select()
        .eq('customer_id', customerId)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((r) => CoachFeedbackItem.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<CoachCustomerWellnessRow>> fetchCoachWellnessSummaries(
    String customerId,
  ) async {
    final rows = await _client
        .from('v_daily_wellness_summary')
        .select()
        .eq('customer_id', customerId)
        .order('log_date', ascending: false)
        .limit(14);

    return (rows as List<dynamic>)
        .map(
          (r) => CoachCustomerWellnessRow.fromJson(r as Map<String, dynamic>),
        )
        .toList();
  }

  @override
  Future<SignedPhotoView> createSignedViewUrl(String entryId) async {
    final response = await _client.functions.invoke(
      'media-create-view-url',
      body: {'entry_id': entryId},
    );

    if (response.status < 200 || response.status >= 300) {
      throw Exception(
          'Unable to open private photo (HTTP ${response.status}).');
    }

    final data = response.data as Map<String, dynamic>;
    return SignedPhotoView(
      entryId: data['entry_id'] as String,
      signedUrl: data['signed_url'] as String,
      ttlSeconds: (data['ttl_seconds'] as num?)?.toInt() ?? 120,
    );
  }

  @override
  Future<void> deleteFoodPhoto(String entryId) async {
    final response = await _client.functions.invoke(
      'media-delete-food-photo',
      body: {'entry_id': entryId},
    );
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Unable to delete photo (HTTP ${response.status}).');
    }
  }

  @override
  Future<void> markFeedbackRead(String feedbackId) async {
    await _client
        .from('coach_feedback')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()}).eq(
            'id', feedbackId);
  }

  @override
  Future<void> sendCoachFeedback({
    required String organizationId,
    required String branchId,
    required String customerId,
    required String coachId,
    required CoachFeedbackType type,
    required String message,
    String? foodEntryId,
    String? wellnessLogId,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Feedback message cannot be empty.');
    }
    await _client.from('coach_feedback').insert({
      'organization_id': organizationId,
      'branch_id': branchId,
      'customer_id': customerId,
      'coach_id': coachId,
      'feedback_type': type.wireValue,
      'food_entry_id': foodEntryId,
      'wellness_log_id': wellnessLogId,
      'message': trimmed,
    });
  }
}
