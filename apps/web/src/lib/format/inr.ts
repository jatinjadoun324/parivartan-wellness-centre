// INR minor-unit (paise) display formatting helpers (OD-01).

export function formatInrFromMinor(amountMinor: number): string {
  const rupees = amountMinor / 100;
  return new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency: "INR",
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(rupees);
}

export function formatBpsAsPercent(bps: number): string {
  return `${(bps / 100).toFixed(2)}%`;
}
