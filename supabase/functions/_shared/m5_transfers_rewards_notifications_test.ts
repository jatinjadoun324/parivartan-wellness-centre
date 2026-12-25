// Unit tests for M5 helpers: cross-branch opt-in flag (OD-05 Option 1),
// quiet hours wrap-around, priority bypass, preferences, and FCM retry (OD-13).

import {
  computeFcmRetryBackoffSeconds,
  isCrossBranchBookingAllowed,
  isPushEnabledForType,
  isWithinQuietHours,
  type NotificationPreferenceFlags,
  shouldDeactivateFcmToken,
  shouldDeferPush,
} from "./m5.ts";

function assertEquals<T>(actual: T, expected: T, msg?: string): void {
  if (actual !== expected) {
    throw new Error(`${msg ?? "Assertion failed"}: expected ${expected}, got ${actual}`);
  }
}

const DEFAULT_PREFS: NotificationPreferenceFlags = {
  promotionalEnabled: false,
  sessionEventRemindersEnabled: true,
  wellnessRemindersEnabled: true,
  challengeRewardEnabled: true,
  quietHoursEnabled: true,
  quietHoursStart: "21:00",
  quietHoursEnd: "08:00",
};

Deno.test("isCrossBranchBookingAllowed enforces explicit plan opt-in (OD-05 Option 1)", () => {
  assertEquals(isCrossBranchBookingAllowed("a", "a", false), true);
  assertEquals(isCrossBranchBookingAllowed("a", "b", false), false);
  assertEquals(isCrossBranchBookingAllowed("a", "b", true), true);
  assertEquals(isCrossBranchBookingAllowed(null, "b", true), false);
});

Deno.test("isWithinQuietHours handles overnight 21:00-08:00 and same-day windows", () => {
  assertEquals(isWithinQuietHours(22, 30, "21:00", "08:00"), true);
  assertEquals(isWithinQuietHours(7, 59, "21:00", "08:00"), true);
  assertEquals(isWithinQuietHours(8, 0, "21:00", "08:00"), false);
  assertEquals(isWithinQuietHours(20, 59, "21:00", "08:00"), false);
  assertEquals(isWithinQuietHours(14, 0, "13:00", "15:00"), true);
  assertEquals(isWithinQuietHours(16, 0, "13:00", "15:00"), false);
});

Deno.test("shouldDeferPush bypasses quiet hours for critical_security and 2h waitlist offers", () => {
  assertEquals(
    shouldDeferPush({
      priority: "critical_security",
      notificationType: "security_mfa_reset",
      quietHoursEnabled: true,
      inQuietHours: true,
    }),
    false,
  );
  assertEquals(
    shouldDeferPush({
      priority: "standard",
      notificationType: "session_waitlist_offer",
      quietHoursEnabled: true,
      inQuietHours: true,
    }),
    false,
  );
  assertEquals(
    shouldDeferPush({
      priority: "standard",
      notificationType: "coach_feedback_received",
      quietHoursEnabled: true,
      inQuietHours: true,
    }),
    true,
  );
});

Deno.test("isPushEnabledForType honors opt-out promos and locks critical_security ON", () => {
  assertEquals(isPushEnabledForType("critical_security", "security_transfer", DEFAULT_PREFS), true);
  assertEquals(isPushEnabledForType("promotional", "promo_summer", DEFAULT_PREFS), false);
  assertEquals(isPushEnabledForType("standard", "session_reminder_24h", DEFAULT_PREFS), true);
  assertEquals(isPushEnabledForType("standard", "reward_earned", DEFAULT_PREFS), true);
});

Deno.test("FCM retry backoff and invalid token cleanup behave deterministically", () => {
  assertEquals(computeFcmRetryBackoffSeconds(1), 60);
  assertEquals(computeFcmRetryBackoffSeconds(2), 300);
  assertEquals(computeFcmRetryBackoffSeconds(3), 900);
  assertEquals(computeFcmRetryBackoffSeconds(4), null);
  assertEquals(shouldDeactivateFcmToken("UNREGISTERED"), true);
  assertEquals(shouldDeactivateFcmToken("INVALID_ARGUMENT"), true);
  assertEquals(shouldDeactivateFcmToken("UNAVAILABLE"), false);
});
