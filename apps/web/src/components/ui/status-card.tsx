import type { ReactNode } from "react";

export type StatusCardTone = "forest" | "orange" | "neutral";

export interface StatusCardProps {
  eyebrow: string;
  title: string;
  description: string;
  tone?: StatusCardTone;
  children?: ReactNode;
}

const eyebrowColors: Record<StatusCardTone, string> = {
  forest: "text-parivartan-forest",
  orange: "text-parivartan-orange",
  neutral: "text-parivartan-muted",
};

export function StatusCard({
  eyebrow,
  title,
  description,
  tone = "neutral",
  children,
}: StatusCardProps) {
  return (
    <section className="rounded-2xl border border-parivartan-border bg-white p-6 shadow-sm">
      <p
        className={`text-xs font-semibold uppercase tracking-widest ${eyebrowColors[tone]}`}
      >
        {eyebrow}
      </p>
      <h2 className="mt-2 text-lg font-semibold text-parivartan-charcoal">
        {title}
      </h2>
      <p className="mt-2 text-sm leading-relaxed text-parivartan-muted">
        {description}
      </p>
      {children ? <div className="mt-5">{children}</div> : null}
    </section>
  );
}
