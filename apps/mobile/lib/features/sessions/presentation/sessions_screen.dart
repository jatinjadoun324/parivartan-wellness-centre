import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../../core/network/supabase_provider.dart';
import '../../food_gallery/application/food_gallery_providers.dart';
import '../domain/session_models.dart';

final publishedSessionsProvider =
    FutureProvider.autoDispose<List<ClubSessionItem>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!online || client == null) return const [];
  final rows = await client
      .from('club_sessions')
      .select()
      .eq('status', 'published')
      .order('starts_at', ascending: true);
  return (rows as List<dynamic>)
      .map((r) => ClubSessionItem.fromJson(r as Map<String, dynamic>))
      .toList();
});

final mySessionBookingsProvider =
    FutureProvider.autoDispose<List<SessionBookingItem>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!online || client == null) return const [];
  final rows = await client
      .from('session_bookings')
      .select('id, session_id, status, offer_expires_at')
      .inFilter('status', ['booked', 'waitlisted', 'offered']);
  return (rows as List<dynamic>)
      .map((r) => SessionBookingItem.fromJson(r as Map<String, dynamic>))
      .toList();
});

/// Club Sessions booking & FIFO waitlist screen (OD-02, OD-12, OD-15 online-only).
class SessionsScreen extends ConsumerWidget {
  const SessionsScreen({super.key});

  Future<void> _runRpc(
    BuildContext context,
    WidgetRef ref,
    String fnName,
    Map<String, dynamic> params,
    String successMessage,
  ) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    try {
      await client.rpc<dynamic>(fnName, params: params);
      ref.invalidate(mySessionBookingsProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMessage)),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(isDeviceOnlineProvider);
    final sessionsAsync = ref.watch(publishedSessionsProvider);
    final bookingsAsync = ref.watch(mySessionBookingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Club Sessions')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Card(
              color: ParivartanColors.forestGreenTint,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Booking rules: Active membership required (grace period blocked). '
                  'Max $maxUpcomingConfirmedBookings upcoming confirmed bookings. '
                  '${defaultSessionCancelCutoffHours}h cancellation cutoff. '
                  'Waitlist offers stay valid for $waitlistOfferWindowHours hours.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!online)
              const Card(
                color: ParivartanColors.warmOrangeTint,
                child: ListTile(
                  leading:
                      Icon(Icons.wifi_off, color: ParivartanColors.warmOrange),
                  title: Text('Online connection required'),
                  subtitle: Text(
                    'Session bookings and waitlist offers require live capacity verification.',
                  ),
                ),
              )
            else
              sessionsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text('Unable to load sessions: $error'),
                data: (sessions) {
                  final bookings =
                      bookingsAsync.valueOrNull ?? const <SessionBookingItem>[];
                  final bySession = {
                    for (final b in bookings) b.sessionId: b,
                  };
                  if (sessions.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No upcoming sessions published yet.'),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final session in sessions)
                        _SessionCard(
                          session: session,
                          booking: bySession[session.id],
                          onBook: () => _runRpc(
                            context,
                            ref,
                            'rpc_book_club_session',
                            {'p_session_id': session.id},
                            'Booking request processed.',
                          ),
                          onAcceptOffer: (bookingId) => _runRpc(
                            context,
                            ref,
                            'rpc_accept_waitlist_offer',
                            {'p_booking_id': bookingId},
                            'Seat offer confirmed!',
                          ),
                          onCancel: (bookingId) => _runRpc(
                            context,
                            ref,
                            'rpc_cancel_session_booking',
                            {'p_booking_id': bookingId},
                            'Booking cancelled.',
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.booking,
    required this.onBook,
    required this.onAcceptOffer,
    required this.onCancel,
  });

  final ClubSessionItem session;
  final SessionBookingItem? booking;
  final VoidCallback onBook;
  final ValueChanged<String> onAcceptOffer;
  final ValueChanged<String> onCancel;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final b = booking;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              session.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              '${session.startsAt.toLocal()} • ${session.capacity} seats • '
              '${session.cancellationCutoffHours}h cancel cutoff',
              style: const TextStyle(
                fontSize: 12,
                color: ParivartanColors.mutedText,
              ),
            ),
            const SizedBox(height: 10),
            if (b == null)
              FilledButton(
                onPressed: onBook,
                child: const Text('Book / Join Waitlist'),
              )
            else if (b.isOfferStillActive(now))
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => onAcceptOffer(b.id),
                      child: const Text('Accept Offered Seat (2h)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => onCancel(b.id),
                    child: const Text('Decline'),
                  ),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Chip(label: Text(b.status.label)),
                  TextButton(
                    onPressed: () => onCancel(b.id),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
