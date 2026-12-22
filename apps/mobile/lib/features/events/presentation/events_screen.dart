import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../../core/network/supabase_provider.dart';
import '../../food_gallery/application/food_gallery_providers.dart';
import '../domain/event_models.dart';

final publishedEventsProvider =
    FutureProvider.autoDispose<List<WellnessEventItem>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!online || client == null) return const [];
  final rows = await client
      .from('events')
      .select()
      .eq('status', 'published')
      .order('starts_at', ascending: true);
  return (rows as List<dynamic>)
      .map((r) => WellnessEventItem.fromJson(r as Map<String, dynamic>))
      .toList();
});

final myEventRegistrationsProvider =
    FutureProvider.autoDispose<List<EventRegistrationItem>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!online || client == null) return const [];
  final rows = await client
      .from('event_registrations')
      .select('id, event_id, status, bib_number')
      .neq('status', 'cancelled');
  return (rows as List<dynamic>)
      .map((r) => EventRegistrationItem.fromJson(r as Map<String, dynamic>))
      .toList();
});

/// Events & Marathons screen (OD-01, OD-03 Option A strict NO-Refund, OD-11).
class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});

  Future<void> _showPreRegisterDisclosure(
    BuildContext context,
    WidgetRef ref,
    WellnessEventItem event,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(event.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              event.isPaid
                  ? 'Fee: Paid in INR (₹) via Razorpay — verified server-side only.'
                  : 'Fee: Free community event.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(event.cancellationTermsText),
            const SizedBox(height: 8),
            const Text(
              'Non-refundable (OD-03 Option A).',
              style: TextStyle(
                color: ParivartanColors.warmOrange,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(event.isPaid ? 'Continue to Checkout' : 'Register'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    try {
      if (!event.isPaid) {
        await client.rpc<dynamic>(
          'rpc_register_event',
          params: {'p_event_id': event.id},
        );
        ref.invalidate(myEventRegistrationsProvider);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registration confirmed!')),
        );
      } else {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Paid event checkout calls POST /event-create-order; '
              'confirmation & bib number appear after server webhook verification.',
            ),
          ),
        );
      }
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
    final eventsAsync = ref.watch(publishedEventsProvider);
    final regsAsync = ref.watch(myEventRegistrationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Events & Marathons')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Card(
              color: ParivartanColors.forestGreenTint,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  '48-hour self-cancellation cutoff before event start. '
                  'Later requests require organizer approval. '
                  'All paid registrations are non-refundable (OD-03 Option A).',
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
                    'Event registration and Razorpay verification require live connectivity.',
                  ),
                ),
              )
            else
              eventsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text('Unable to load events: $error'),
                data: (events) {
                  final regs =
                      regsAsync.valueOrNull ?? const <EventRegistrationItem>[];
                  final byEvent = {for (final r in regs) r.eventId: r};
                  if (events.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No events published yet.'),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final event in events)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  event.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${event.isPaid ? 'Paid (INR)' : 'Free'} • '
                                  '${event.startsAt.toLocal()}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: ParivartanColors.mutedText,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (byEvent[event.id] != null)
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      Chip(
                                        label: Text(byEvent[event.id]!.status),
                                      ),
                                      if (byEvent[event.id]!.bibNumber != null)
                                        Chip(
                                          label: Text(
                                            'Bib: ${byEvent[event.id]!.bibNumber}',
                                          ),
                                        ),
                                    ],
                                  )
                                else
                                  FilledButton(
                                    onPressed: () => _showPreRegisterDisclosure(
                                      context,
                                      ref,
                                      event,
                                    ),
                                    child: Text(
                                      event.isPaid
                                          ? 'View Fees & Register'
                                          : 'Register (Free)',
                                    ),
                                  ),
                              ],
                            ),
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
