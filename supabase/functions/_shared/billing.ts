// Pure minor-unit INR billing, proration, configurable GST, and backdating helpers.
// Zero floating-point currency bugs; zero hardcoded GST rates (OD-01, OD-02).

import type { AppRole } from "./rbac.ts";

export interface TaxConfig {
  gstEnabled: boolean;
  gstRateBps: number;
  taxInclusive: boolean;
  caVerifiedAt: string | null;
}

export interface TaxCalculation {
  subtotalMinor: number;
  taxMinor: number;
  totalMinor: number;
  taxRateBps: number;
  documentType: "payment_receipt" | "tax_invoice";
}

/**
 * Computes configurable GST strictly in integer paise.
 * Never charges GST unless `gstEnabled === true`, `caVerifiedAt` is set, and `gstRateBps > 0`.
 */
export function calculateConfigurableTax(
  basePriceMinor: number,
  config: TaxConfig | null,
): TaxCalculation {
  if (basePriceMinor < 0 || !Number.isInteger(basePriceMinor)) {
    throw new Error("basePriceMinor must be a non-negative integer.");
  }

  const gstActive =
    config !== null &&
    config.gstEnabled &&
    config.caVerifiedAt !== null &&
    config.gstRateBps > 0;

  if (!gstActive) {
    return {
      subtotalMinor: basePriceMinor,
      taxMinor: 0,
      totalMinor: basePriceMinor,
      taxRateBps: 0,
      documentType: "payment_receipt",
    };
  }

  const rateBps = config.gstRateBps;
  if (config.taxInclusive) {
    const subtotalMinor = Math.round((basePriceMinor * 10000) / (10000 + rateBps));
    const taxMinor = basePriceMinor - subtotalMinor;
    return {
      subtotalMinor,
      taxMinor,
      totalMinor: basePriceMinor,
      taxRateBps: rateBps,
      documentType: "tax_invoice",
    };
  }

  const taxMinor = Math.floor((basePriceMinor * rateBps) / 10000);
  return {
    subtotalMinor: basePriceMinor,
    taxMinor,
    totalMinor: basePriceMinor + taxMinor,
    taxRateBps: rateBps,
    documentType: "tax_invoice",
  };
}

export interface ProrationInput {
  currentPriceMinor: number;
  currentDurationDays: number;
  currentTierRank: number;
  targetPriceMinor: number;
  targetDurationDays: number;
  targetTierRank: number;
  remainingDays: number;
}

export interface ProrationResult {
  creditMinor: number;
  newCostMinor: number;
  proratedSubtotalMinor: number;
}

/**
 * Deterministic integer minor-unit proration for immediate upgrades (OD-02).
 */
export function calculateUpgradeProration(input: ProrationInput): ProrationResult {
  if (input.targetTierRank <= input.currentTierRank) {
    throw new Error("Upgrade target plan must have a higher tier_rank than current plan.");
  }
  const rem = Math.max(0, Math.floor(input.remainingDays));
  const dailyOld = Math.floor(input.currentPriceMinor / input.currentDurationDays);
  const creditMinor = Math.min(input.currentPriceMinor, dailyOld * rem);
  const dailyNew = Math.floor(input.targetPriceMinor / input.targetDurationDays);
  const newCostMinor = dailyNew * rem;
  const proratedSubtotalMinor = Math.max(0, newCostMinor - creditMinor);

  return {
    creditMinor,
    newCostMinor,
    proratedSubtotalMinor,
  };
}

export interface BackdateDecision {
  allowed: boolean;
  reason?: string;
}

/**
 * Enforces OD-02 manual backdating bounds:
 * - 0 days: allowed
 * - 1..7 days: allowed for authorized admins WITH mandatory reason
 * - >7 days: requires org_owner role AND mandatory reason
 */
export function evaluateBackdatePermission(
  backdatedDays: number,
  exercisedRole: AppRole,
  reason: string | null,
): BackdateDecision {
  if (backdatedDays <= 0) return { allowed: true };
  if (!reason || reason.trim().length === 0) {
    return {
      allowed: false,
      reason: "A mandatory reason is required when backdating a manual membership.",
    };
  }
  if (backdatedDays > 7 && exercisedRole !== "org_owner") {
    return {
      allowed: false,
      reason: "Backdating more than 7 days requires org_owner approval.",
    };
  }
  return { allowed: true };
}
