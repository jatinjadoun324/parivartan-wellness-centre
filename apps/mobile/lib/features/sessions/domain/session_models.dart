/// Club Session & Booking models matching migrations `0020` and `0024` (OD-12).
const int maxUpcomingConfirmedBookings = 3;
const int defaultSessionCancelCutoffHours = 6;
const int waitlistOfferWindowHours = 2;

enum SessionBookingStatus {
  booked('booked', 'Booked'),
  waitlisted('waitlisted', 'Waitlisted'),
  offered('offered', 'Seat Offered'),
  offerExpired('offer_expired', 'Offer Expired'),
  cancelled('cancelled', 'Cancelled'),
  attended('attended', 'Attended'),
  noShow('no_show', 'No Show');

  const SessionBookingStatus(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static SessionBookingStatus fromWire(String? raw) {
    for (final value in SessionBookingStatus.values) {
      if (value.wireValue == raw) return value;
    }
    return SessionBookingStatus.booked;
  }
}

class ClubSessionItem {
  const ClubSessionItem({
    required this.id,
    required this.branchId,
    required this.title,
    required this.startsAt,
    required this.endsAt,
    required this.capacity,
    required this.cancellationCutoffHours,
    this.description,
    this.locationRoom,
  });

  final String id;
  final String branchId;
  final String title;
  final String? description;
  final String? locationRoom;
  final DateTime startsAt;
  final DateTime endsAt;
  final int capacity;
  final int cancellationCutoffHours;

  factory ClubSessionItem.fromJson(Map<String, dynamic> json) {
    return ClubSessionItem(
      id: json['id'] as String,
      branchId: json['branch_id'] as String,
      title: (json['title'] as String?) ?? 'Session',
      description: json['description'] as String?,
      locationRoom: json['location_room'] as String?,
      startsAt: DateTime.parse(json['starts_at'] as String),
      endsAt: DateTime.parse(json['ends_at'] as String),
      capacity: (json['capacity'] as num?)?.toInt() ?? 1,
      cancellationCutoffHours:
          (json['cancellation_cutoff_hours'] as num?)?.toInt() ??
              defaultSessionCancelCutoffHours,
    );
  }
}

class SessionBookingItem {
  const SessionBookingItem({
    required this.id,
    required this.sessionId,
    required this.status,
    this.offerExpiresAt,
  });

  final String id;
  final String sessionId;
  final SessionBookingStatus status;
  final DateTime? offerExpiresAt;

  bool isOfferStillActive(DateTime now) =>
      status == SessionBookingStatus.offered &&
      offerExpiresAt != null &&
      offerExpiresAt!.isAfter(now);

  factory SessionBookingItem.fromJson(Map<String, dynamic> json) {
    return SessionBookingItem(
      id: json['id'] as String,
      sessionId: json['session_id'] as String,
      status: SessionBookingStatus.fromWire(json['status'] as String?),
      offerExpiresAt: json['offer_expires_at'] != null
          ? DateTime.parse(json['offer_expires_at'] as String)
          : null,
    );
  }
}

/// OD-12: Customers may self-cancel up to `cancellationCutoffHours` (default 6h)
/// before session start.
bool canSelfCancelSession({
  required DateTime startsAt,
  required int cutoffHours,
  required DateTime now,
}) {
  final deadline = startsAt.subtract(Duration(hours: cutoffHours));
  return !now.isAfter(deadline);
}
