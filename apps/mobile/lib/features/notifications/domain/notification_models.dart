/// Approved OD-13 quiet-hours defaults (21:00–08:00 local).
const String defaultQuietHoursStart = '21:00';
const String defaultQuietHoursEnd = '08:00';

/// Persistent in-app notification row from `public.notifications`.
class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.priority,
    required this.status,
    required this.createdAt,
    this.readAt,
  });

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      id: json['id'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      priority: json['priority'] as String? ?? 'standard',
      status: json['status'] as String? ?? 'queued',
      createdAt: DateTime.parse(json['created_at'] as String),
      readAt: json['read_at'] == null
          ? null
          : DateTime.parse(json['read_at'] as String),
    );
  }

  final String id;
  final String title;
  final String body;
  final String priority;
  final String status;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isUnread => status != 'read' && readAt == null;
  bool get isCriticalSecurity => priority == 'critical_security';
}

/// User notification preferences (`public.notification_preferences`).
class NotificationPrefs {
  const NotificationPrefs({
    this.promotionalEnabled = false,
    this.sessionEventRemindersEnabled = true,
    this.wellnessRemindersEnabled = true,
    this.challengeRewardEnabled = true,
    this.quietHoursEnabled = true,
    this.quietHoursStart = defaultQuietHoursStart,
    this.quietHoursEnd = defaultQuietHoursEnd,
  });

  factory NotificationPrefs.fromJson(Map<String, dynamic> json) {
    return NotificationPrefs(
      promotionalEnabled: json['promotional_enabled'] as bool? ?? false,
      sessionEventRemindersEnabled:
          json['session_event_reminders_enabled'] as bool? ?? true,
      wellnessRemindersEnabled:
          json['wellness_reminders_enabled'] as bool? ?? true,
      challengeRewardEnabled: json['challenge_reward_enabled'] as bool? ?? true,
      quietHoursEnabled: json['quiet_hours_enabled'] as bool? ?? true,
      quietHoursStart:
          (json['quiet_hours_start'] as String? ?? defaultQuietHoursStart)
              .substring(0, 5),
      quietHoursEnd:
          (json['quiet_hours_end'] as String? ?? defaultQuietHoursEnd)
              .substring(0, 5),
    );
  }

  final bool promotionalEnabled;
  final bool sessionEventRemindersEnabled;
  final bool wellnessRemindersEnabled;
  final bool challengeRewardEnabled;
  final bool quietHoursEnabled;
  final String quietHoursStart;
  final String quietHoursEnd;

  NotificationPrefs copyWith({
    bool? promotionalEnabled,
    bool? sessionEventRemindersEnabled,
    bool? wellnessRemindersEnabled,
    bool? challengeRewardEnabled,
    bool? quietHoursEnabled,
    String? quietHoursStart,
    String? quietHoursEnd,
  }) {
    return NotificationPrefs(
      promotionalEnabled: promotionalEnabled ?? this.promotionalEnabled,
      sessionEventRemindersEnabled:
          sessionEventRemindersEnabled ?? this.sessionEventRemindersEnabled,
      wellnessRemindersEnabled:
          wellnessRemindersEnabled ?? this.wellnessRemindersEnabled,
      challengeRewardEnabled:
          challengeRewardEnabled ?? this.challengeRewardEnabled,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
    );
  }
}
