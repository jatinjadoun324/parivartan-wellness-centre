import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../../core/network/supabase_provider.dart';
import '../../auth/application/auth_controller.dart';
import '../../food_gallery/application/food_gallery_providers.dart';
import '../domain/notification_models.dart';

final myNotificationsProvider =
    FutureProvider.autoDispose<List<AppNotificationItem>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!online || client == null) return const [];
  final rows = await client
      .from('notifications')
      .select('id, title, body, priority, status, created_at, read_at')
      .order('created_at', ascending: false)
      .limit(50);
  return (rows as List<dynamic>)
      .map((r) => AppNotificationItem.fromJson(r as Map<String, dynamic>))
      .toList();
});

final myNotificationPrefsProvider =
    FutureProvider.autoDispose<NotificationPrefs>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  final client = ref.watch(supabaseClientProvider);
  final userId = ref.watch(authControllerProvider).valueOrNull?.profile?.id;
  if (!online || client == null || userId == null) {
    return const NotificationPrefs();
  }
  final row = await client
      .from('notification_preferences')
      .select()
      .eq('user_id', userId)
      .maybeSingle();
  if (row == null) return const NotificationPrefs();
  return NotificationPrefs.fromJson(row);
});

/// Persistent in-app notification centre + preferences (OD-13).
/// In-app notifications remain available even when push alerts are disabled.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  NotificationPrefs _draft = const NotificationPrefs();
  bool _hydrated = false;
  bool _saving = false;

  Future<void> _markRead(String id) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    await client.from('notifications').update({
      'status': 'read',
      'read_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
    ref.invalidate(myNotificationsProvider);
  }

  Future<void> _savePrefs() async {
    final client = ref.read(supabaseClientProvider);
    final userId = ref.read(authControllerProvider).valueOrNull?.profile?.id;
    if (client == null || userId == null) return;
    setState(() => _saving = true);
    try {
      await client.from('notification_preferences').upsert({
        'user_id': userId,
        'promotional_enabled': _draft.promotionalEnabled,
        'session_event_reminders_enabled': _draft.sessionEventRemindersEnabled,
        'wellness_reminders_enabled': _draft.wellnessRemindersEnabled,
        'challenge_reward_enabled': _draft.challengeRewardEnabled,
        'quiet_hours_enabled': _draft.quietHoursEnabled,
        'quiet_hours_start': _draft.quietHoursStart,
        'quiet_hours_end': _draft.quietHoursEnd,
      });
      ref.invalidate(myNotificationPrefsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notification preferences saved.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(isDeviceOnlineProvider);
    final inboxAsync = ref.watch(myNotificationsProvider);
    final prefsAsync = ref.watch(myNotificationPrefsProvider);

    prefsAsync.whenData((value) {
      if (!_hydrated) {
        _draft = value;
        _hydrated = true;
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Card(
              color: ParivartanColors.forestGreenTint,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Push alerts are optional. Your in-app inbox stays active '
                  'even when push notifications are disabled. '
                  'Default quiet hours: $defaultQuietHoursStart–$defaultQuietHoursEnd '
                  'local time. Critical security alerts and 2-hour waitlist offers bypass quiet hours.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Preferences',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Session & event reminders'),
                    value: _draft.sessionEventRemindersEnabled,
                    onChanged: (v) => setState(
                      () => _draft =
                          _draft.copyWith(sessionEventRemindersEnabled: v),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Wellness reminders'),
                    value: _draft.wellnessRemindersEnabled,
                    onChanged: (v) => setState(
                      () =>
                          _draft = _draft.copyWith(wellnessRemindersEnabled: v),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Challenges & rewards'),
                    value: _draft.challengeRewardEnabled,
                    onChanged: (v) => setState(
                      () => _draft = _draft.copyWith(challengeRewardEnabled: v),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Promotional announcements'),
                    value: _draft.promotionalEnabled,
                    onChanged: (v) => setState(
                      () => _draft = _draft.copyWith(promotionalEnabled: v),
                    ),
                  ),
                  SwitchListTile(
                    title: Text(
                      'Quiet hours (${_draft.quietHoursStart}–${_draft.quietHoursEnd})',
                    ),
                    value: _draft.quietHoursEnabled,
                    onChanged: (v) => setState(
                      () => _draft = _draft.copyWith(quietHoursEnabled: v),
                    ),
                  ),
                  if (online)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _saving ? null : _savePrefs,
                          child: Text(
                            _saving ? 'Saving…' : 'Save Preferences',
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'In-App Inbox',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (!online)
              const Card(
                color: ParivartanColors.warmOrangeTint,
                child: ListTile(
                  leading:
                      Icon(Icons.wifi_off, color: ParivartanColors.warmOrange),
                  title: Text('Online connection required'),
                  subtitle: Text(
                    'Connect to refresh your in-app notifications.',
                  ),
                ),
              )
            else
              inboxAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) =>
                    Text('Unable to load notifications: $error'),
                data: (items) {
                  if (items.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No notifications yet.'),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final n in items)
                        Card(
                          child: ListTile(
                            leading: Icon(
                              n.isCriticalSecurity
                                  ? Icons.security_outlined
                                  : Icons.notifications_outlined,
                              color: n.isCriticalSecurity
                                  ? ParivartanColors.errorRed
                                  : ParivartanColors.forestGreen,
                            ),
                            title: Text(n.title),
                            subtitle: Text(n.body),
                            trailing: n.isUnread
                                ? TextButton(
                                    onPressed: () => _markRead(n.id),
                                    child: const Text('Read'),
                                  )
                                : const Text('Read'),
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
