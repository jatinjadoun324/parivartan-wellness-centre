/// Private Food Gallery & Coach Feedback domain models matching PostgreSQL
/// migrations `0016`–`0019` and Edge Functions (OD-04, OD-09).
const int maxFoodPhotosPerDay = 5;
const int maxFoodPhotoBytes = 8388608; // 8 MB
const int foodPhotoRetentionDays = 90;
const Set<String> allowedFoodMimeTypes = {
  'image/jpeg',
  'image/png',
  'image/webp',
};

enum MealType {
  breakfast('breakfast', 'Breakfast'),
  lunch('lunch', 'Lunch'),
  dinner('dinner', 'Dinner'),
  snack('snack', 'Snack'),
  beverage('beverage', 'Beverage'),
  other('other', 'Other');

  const MealType(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static MealType fromWire(String? raw) {
    for (final value in MealType.values) {
      if (value.wireValue == raw) return value;
    }
    return MealType.other;
  }
}

enum FoodUploadStatus {
  pendingUpload('pending_upload', 'Uploading'),
  uploaded('uploaded', 'Validating'),
  validated('validated', 'Private & Verified'),
  rejected('rejected', 'Rejected'),
  deleted('deleted', 'Deleted');

  const FoodUploadStatus(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static FoodUploadStatus fromWire(String? raw) {
    for (final value in FoodUploadStatus.values) {
      if (value.wireValue == raw) return value;
    }
    return FoodUploadStatus.pendingUpload;
  }
}

enum CoachFeedbackType {
  foodEntry('food_entry'),
  wellnessLog('wellness_log'),
  general('general');

  const CoachFeedbackType(this.wireValue);

  final String wireValue;

  static CoachFeedbackType fromWire(String? raw) {
    for (final value in CoachFeedbackType.values) {
      if (value.wireValue == raw) return value;
    }
    return CoachFeedbackType.general;
  }
}

class FoodGalleryEntry {
  const FoodGalleryEntry({
    required this.id,
    required this.customerId,
    required this.mealType,
    required this.photoDate,
    required this.uploadStatus,
    required this.declaredMimeType,
    required this.expiresAt,
    required this.createdAt,
    this.caption,
    this.verifiedMimeType,
    this.fileSizeBytes,
    this.rejectionReason,
  });

  final String id;
  final String customerId;
  final MealType mealType;
  final String photoDate;
  final FoodUploadStatus uploadStatus;
  final String declaredMimeType;
  final String? verifiedMimeType;
  final int? fileSizeBytes;
  final String? caption;
  final String? rejectionReason;
  final DateTime expiresAt;
  final DateTime createdAt;

  bool get isValidated => uploadStatus == FoodUploadStatus.validated;

  bool get countsTowardDailyQuota =>
      uploadStatus == FoodUploadStatus.pendingUpload ||
      uploadStatus == FoodUploadStatus.uploaded ||
      uploadStatus == FoodUploadStatus.validated;

  factory FoodGalleryEntry.fromJson(Map<String, dynamic> json) {
    return FoodGalleryEntry(
      id: json['id'] as String,
      customerId: json['customer_id'] as String,
      mealType: MealType.fromWire(json['meal_type'] as String?),
      photoDate: json['photo_date'] as String,
      uploadStatus: FoodUploadStatus.fromWire(json['upload_status'] as String?),
      declaredMimeType: (json['declared_mime_type'] as String?) ?? 'image/jpeg',
      verifiedMimeType: json['verified_mime_type'] as String?,
      fileSizeBytes: (json['file_size_bytes'] as num?)?.toInt(),
      caption: json['caption'] as String?,
      rejectionReason: json['rejection_reason'] as String?,
      expiresAt: DateTime.parse(json['expires_at'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class CoachFeedbackItem {
  const CoachFeedbackItem({
    required this.id,
    required this.customerId,
    required this.coachId,
    required this.feedbackType,
    required this.message,
    required this.createdAt,
    this.foodEntryId,
    this.wellnessLogId,
    this.readAt,
  });

  final String id;
  final String customerId;
  final String coachId;
  final CoachFeedbackType feedbackType;
  final String? foodEntryId;
  final String? wellnessLogId;
  final String message;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isUnread => readAt == null;

  factory CoachFeedbackItem.fromJson(Map<String, dynamic> json) {
    return CoachFeedbackItem(
      id: json['id'] as String,
      customerId: json['customer_id'] as String,
      coachId: json['coach_id'] as String,
      feedbackType:
          CoachFeedbackType.fromWire(json['feedback_type'] as String?),
      foodEntryId: json['food_entry_id'] as String?,
      wellnessLogId: json['wellness_log_id'] as String?,
      message: (json['message'] as String?) ?? '',
      readAt: json['read_at'] != null
          ? DateTime.parse(json['read_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class CoachCustomerWellnessRow {
  const CoachCustomerWellnessRow({
    required this.logDate,
    required this.hydrationMl,
    required this.activityMinutes,
    required this.habitsCompletedCount,
    required this.habitsTotalCount,
    this.wellnessLogId,
    this.totalSteps,
    this.sleepMinutes,
    this.checkinStatus,
    this.personalReflection,
  });

  final String logDate;
  final String? wellnessLogId;
  final int hydrationMl;
  final int activityMinutes;
  final int? totalSteps;
  final int? sleepMinutes;
  final String? checkinStatus;
  final String? personalReflection;
  final int habitsCompletedCount;
  final int habitsTotalCount;

  factory CoachCustomerWellnessRow.fromJson(Map<String, dynamic> json) {
    return CoachCustomerWellnessRow(
      logDate: json['log_date'] as String,
      wellnessLogId: json['wellness_log_id'] as String?,
      hydrationMl: (json['hydration_ml'] as num?)?.toInt() ?? 0,
      activityMinutes: (json['activity_minutes'] as num?)?.toInt() ?? 0,
      totalSteps: (json['total_steps'] as num?)?.toInt(),
      sleepMinutes: (json['sleep_minutes'] as num?)?.toInt(),
      checkinStatus: json['checkin_status'] as String?,
      personalReflection: json['personal_reflection'] as String?,
      habitsCompletedCount:
          (json['habits_completed_count'] as num?)?.toInt() ?? 0,
      habitsTotalCount: (json['habits_total_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class SignedPhotoView {
  const SignedPhotoView({
    required this.entryId,
    required this.signedUrl,
    required this.ttlSeconds,
  });

  final String entryId;
  final String signedUrl;
  final int ttlSeconds;
}

class FoodPhotoValidationResult {
  const FoodPhotoValidationResult._({required this.ok, this.errorMessage});

  const FoodPhotoValidationResult.valid() : this._(ok: true);

  const FoodPhotoValidationResult.invalid(String message)
      : this._(ok: false, errorMessage: message);

  final bool ok;
  final String? errorMessage;
}

/// Client-side pre-check mirroring OD-09 server rules (server remains authoritative).
FoodPhotoValidationResult validateFoodPhotoCandidate({
  required String mimeType,
  required int sizeBytes,
  required int usedToday,
}) {
  if (usedToday >= maxFoodPhotosPerDay) {
    return const FoodPhotoValidationResult.invalid(
      'Daily limit reached: maximum 5 photos per day.',
    );
  }
  if (!allowedFoodMimeTypes.contains(mimeType.toLowerCase())) {
    return const FoodPhotoValidationResult.invalid(
      'Only JPEG, PNG, and WebP photos are supported.',
    );
  }
  if (sizeBytes <= 0 || sizeBytes > maxFoodPhotoBytes) {
    return const FoodPhotoValidationResult.invalid(
      'Photo must be between 1 byte and 8 MB.',
    );
  }
  return const FoodPhotoValidationResult.valid();
}
