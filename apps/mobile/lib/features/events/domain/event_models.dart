/// Events, Marathons & Bib models matching migrations `0021` & `0024`
/// (OD-01, OD-03 Option A strict NO-Refund Policy, OD-11).
const int defaultEventCancelCutoffHours = 48;

bool canSelfCancelEvent({
  required DateTime startsAt,
  required int cutoffHours,
  required DateTime now,
}) {
  final deadline = startsAt.subtract(Duration(hours: cutoffHours));
  return !now.isAfter(deadline);
}

class WellnessEventItem {
  const WellnessEventItem({
    required this.id,
    required this.title,
    required this.eventType,
    required this.startsAt,
    required this.cancellationCutoffHours,
    required this.cancellationTermsText,
    required this.isPaid,
    required this.bibNumbersEnabled,
    this.branchId,
    this.locationText,
    this.capacity,
  });

  final String id;
  final String? branchId;
  final String title;
  final String eventType;
  final String? locationText;
  final DateTime startsAt;
  final int cancellationCutoffHours;
  final String cancellationTermsText;
  final bool isPaid;
  final bool bibNumbersEnabled;
  final int? capacity;

  factory WellnessEventItem.fromJson(Map<String, dynamic> json) {
    return WellnessEventItem(
      id: json['id'] as String,
      branchId: json['branch_id'] as String?,
      title: (json['title'] as String?) ?? 'Event',
      eventType: (json['event_type'] as String?) ?? 'event',
      locationText: json['location_text'] as String?,
      startsAt: DateTime.parse(json['starts_at'] as String),
      cancellationCutoffHours:
          (json['cancellation_cutoff_hours'] as num?)?.toInt() ??
              defaultEventCancelCutoffHours,
      cancellationTermsText: (json['cancellation_terms_text'] as String?) ??
          'Self-cancellation allowed up to 48 hours before start. All registrations are non-refundable (OD-03 Option A).',
      isPaid: (json['is_paid'] as bool?) ?? false,
      bibNumbersEnabled: (json['bib_numbers_enabled'] as bool?) ?? false,
      capacity: (json['capacity'] as num?)?.toInt(),
    );
  }
}

class EventRegistrationItem {
  const EventRegistrationItem({
    required this.id,
    required this.eventId,
    required this.status,
    this.bibNumber,
  });

  final String id;
  final String eventId;
  final String status;
  final String? bibNumber;

  factory EventRegistrationItem.fromJson(Map<String, dynamic> json) {
    return EventRegistrationItem(
      id: json['id'] as String,
      eventId: json['event_id'] as String,
      status: (json['status'] as String?) ?? 'registered',
      bibNumber: json['bib_number'] as String?,
    );
  }
}
