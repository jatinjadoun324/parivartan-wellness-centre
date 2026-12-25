// Shared pure helpers for M5 Branch Transfers (OD-05 Option 1),
// Quiet Hours, Notification Priority, Preferences & FCM Retry (OD-13).

export type NotificationPriority =
  | "standard"
  | "promotional"
  | "critical_security";

export interface NotificationPreferenceFlags {
  promotionalEnabled: boolean;
  sessionEventRemindersEnabled: boolean;
  wellnessRemindersEnabled: boolean;
  challengeRewardEnabled: boolean;
  quietHoursEnabled: boolean;
  quietHoursStart: string; // "HH:MM"
  quietHoursEnd: string; // "HH:MM"
}

export function isCrossBranchBookingAllowed(
  homeBranchId: string | null,
  targetBranchId: string,
  activePlanAllowsCrossBranch: boolean,
): boolean {
  if (!homeBranchId) return false;
  if (homeBranchId === targetBranchId) return true;
  return activePlanAllowsCrossBranch === true;
}

function parseMinutes(hhmm: string): number {
  const [h, m] = hhmm.split(":").map((part) => Number.parseInt(part, 10));
  return (h || 0) * 60 + (m || 0);
}

/**
 * Evaluates whether `localMinutes` falls inside `[startHHMM, endHHMM)`.
 * Properly supports overnight wrap-around (e.g., 21:00 -> 08:00) AND same-day ranges.
 */
export function isWithinQuietHours(
  localHour: number,
  localMinute: number,
  startHHMM = "21:00",
  endHHMM = "08:00",
): boolean {
  const current = localHour * 60 + localMinute;
  const start = parseMinutes(startHHMM);
  const end = parseMinutes(endHHMM);
  if (start === end) return false;
  if (start > end) {
    // Overnight window (e.g., 21:00 to 08:00)
    return current >= start || current < end;
  }
  // Same-day window (e.g., 13:00 to 15:00)
  return current >= start && current < end;
}

export function shouldDeferPush(params: {
  priority: NotificationPriority;
  notificationType: string;
  quietHoursEnabled: boolean;
  inQuietHours: boolean;
}): boolean {
  if (params.priority === "critical_security") return false;
  if (params.notificationType === "session_waitlist_offer") return false;
  if (!params.quietHoursEnabled || !params.inQuietHours) return false;
  return true;
}

export function isPushEnabledForType(
  priority: NotificationPriority,
  notificationType: string,
  prefs: NotificationPreferenceFlags,
): boolean {
  if (priority === "critical_security") return true;
  if (priority === "promotional" || notificationType.startsWith("promo_")) {
    return prefs.promotionalEnabled;
  }
  if (
    notificationType.startsWith("session_") ||
    notificationType.startsWith("event_")
  ) {
    return prefs.sessionEventRemindersEnabled;
  }
  if (
    notificationType.startsWith("coach_feedback") ||
    notificationType.startsWith("wellness_")
  ) {
    return prefs.wellnessRemindersEnabled;
  }
  if (
    notificationType.startsWith("reward_") ||
    notificationType.startsWith("challenge_")
  ) {
    return prefs.challengeRewardEnabled;
  }
  return true;
}

export function computeFcmRetryBackoffSeconds(attemptCount: number): number | null {
  if (attemptCount <= 0) return 60;
  if (attemptCount === 1) return 60; // 1 min
  if (attemptCount === 2) return 300; // 5 min
  if (attemptCount === 3) return 900; // 15 min
  return null; // Max retries reached
}

export function shouldDeactivateFcmToken(errorCode: string): boolean {
  const normalized = errorCode.toUpperCase();
  return (
    normalized === "UNREGISTERED" ||
    normalized === "INVALID_ARGUMENT" ||
    normalized === "NOT_FOUND"
  );
}
