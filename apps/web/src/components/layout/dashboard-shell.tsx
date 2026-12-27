"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState, type ReactNode } from "react";
import {
  ArrowRightLeft,
  Award,
  BarChart3,
  Bell,
  BookOpen,
  Building2,
  CalendarDays,
  ClipboardList,
  Clock,
  CreditCard,
  Database,
  Download,
  LayoutDashboard,
  MailPlus,
  Menu,
  ReceiptIndianRupee,
  Settings,
  Shield,
  ShieldAlert,
  Tag,
  Users,
  X,
} from "lucide-react";
import { SignOutButton } from "@/components/auth/sign-out-button";

export interface NavItem {
  label: string;
  href: string;
  icon:
    | "overview"
    | "analytics"
    | "exports"
    | "branches"
    | "members"
    | "invitations"
    | "assignments"
    | "transfers"
    | "plans"
    | "memberships"
    | "payments"
    | "sessions"
    | "events"
    | "rewards"
    | "notifications"
    | "content"
    | "privacy"
    | "retention"
    | "tax"
    | "audit";
}

export const DEFAULT_ADMIN_NAV: readonly NavItem[] = [
  { label: "Overview", href: "/overview", icon: "overview" },
  { label: "Analytics", href: "/analytics", icon: "analytics" },
  { label: "Exports", href: "/exports", icon: "exports" },
  { label: "Branches", href: "/branches", icon: "branches" },
  { label: "Members & Coaches", href: "/members", icon: "members" },
  { label: "Invitations", href: "/invitations", icon: "invitations" },
  { label: "Coach Assignments", href: "/assignments", icon: "assignments" },
  { label: "Transfers", href: "/transfers", icon: "transfers" },
  { label: "Plans", href: "/plans", icon: "plans" },
  { label: "Memberships", href: "/memberships", icon: "memberships" },
  { label: "Payments", href: "/payments", icon: "payments" },
  { label: "Sessions", href: "/sessions", icon: "sessions" },
  { label: "Events", href: "/events", icon: "events" },
  { label: "Rewards", href: "/rewards", icon: "rewards" },
  { label: "Notifications", href: "/notifications", icon: "notifications" },
  { label: "Content Library", href: "/content", icon: "content" },
  { label: "Privacy Requests", href: "/privacy-requests", icon: "privacy" },
  { label: "Retention Settings", href: "/retention-settings", icon: "retention" },
  { label: "Tax & GST Settings", href: "/tax-settings", icon: "tax" },
  { label: "Audit Logs", href: "/audit-logs", icon: "audit" },
] as const;

function NavIcon({ name }: { name: NavItem["icon"] }) {
  switch (name) {
    case "overview":
      return <LayoutDashboard className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "analytics":
      return <BarChart3 className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "exports":
      return <Download className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "branches":
      return <Building2 className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "members":
      return <Users className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "invitations":
      return <MailPlus className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "assignments":
      return <ClipboardList className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "transfers":
      return <ArrowRightLeft className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "plans":
      return <Tag className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "memberships":
      return <CreditCard className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "payments":
      return <ReceiptIndianRupee className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "sessions":
      return <Clock className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "events":
      return <CalendarDays className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "rewards":
      return <Award className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "notifications":
      return <Bell className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "content":
      return <BookOpen className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "privacy":
      return <ShieldAlert className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "retention":
      return <Database className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "tax":
      return <Settings className="h-4 w-4 shrink-0" aria-hidden="true" />;
    case "audit":
      return <Shield className="h-4 w-4 shrink-0" aria-hidden="true" />;
  }
}

export interface DashboardShellProps {
  children: ReactNode;
  navItems?: readonly NavItem[];
  branchLabel?: string;
  roleLabel?: string;
  userName?: string;
}

export function DashboardShell({
  children,
  navItems = DEFAULT_ADMIN_NAV,
  branchLabel = "All Branches",
  roleLabel = "Admin",
  userName,
}: DashboardShellProps) {
  const pathname = usePathname();
  const [mobileOpen, setMobileOpen] = useState(false);

  const sidebarContent = (
    <div className="flex h-full flex-col bg-parivartan-forest text-white">
      <div className="flex items-center justify-between border-b border-white/10 px-5 py-5">
        <div>
          <p className="text-xs font-semibold uppercase tracking-widest text-parivartan-orange-light">
            PARIVARTAN
          </p>
          <p className="text-sm font-medium text-white/90">Admin Dashboard</p>
        </div>
        <button
          type="button"
          onClick={() => setMobileOpen(false)}
          className="rounded-lg p-1.5 text-white/80 hover:bg-white/10 lg:hidden"
          aria-label="Close navigation menu"
        >
          <X className="h-5 w-5" />
        </button>
      </div>

      <nav aria-label="Dashboard navigation" className="flex-1 space-y-1 p-3">
        {navItems.map((item) => {
          const isActive = pathname === item.href;
          return (
            <Link
              key={item.href}
              href={item.href}
              onClick={() => setMobileOpen(false)}
              className={`flex items-center gap-3 rounded-lg px-3 py-2.5 text-sm font-medium transition-colors ${
                isActive
                  ? "bg-white text-parivartan-forest"
                  : "text-white/85 hover:bg-white/10 hover:text-white"
              }`}
            >
              <NavIcon name={item.icon} />
              <span>{item.label}</span>
            </Link>
          );
        })}
      </nav>

      <div className="border-t border-white/10 px-5 py-4 text-xs text-white/75">
        {userName ? <p className="font-medium text-white">{userName}</p> : null}
        <p className="mt-0.5">{branchLabel}</p>
      </div>
    </div>
  );

  return (
    <div className="flex min-h-screen bg-parivartan-surface text-parivartan-charcoal">
      <aside className="hidden w-64 shrink-0 lg:block">{sidebarContent}</aside>

      {mobileOpen ? (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div className="w-64 shrink-0 shadow-xl">{sidebarContent}</div>
          <button
            type="button"
            className="flex-1 bg-black/40"
            aria-label="Dismiss navigation overlay"
            onClick={() => setMobileOpen(false)}
          />
        </div>
      ) : null}

      <div className="flex min-w-0 flex-1 flex-col">
        <header className="flex h-16 items-center justify-between gap-3 border-b border-parivartan-border bg-white px-4 sm:px-6">
          <div className="flex min-w-0 items-center gap-3">
            <button
              type="button"
              onClick={() => setMobileOpen(true)}
              className="rounded-lg p-2 text-parivartan-charcoal hover:bg-parivartan-surface lg:hidden"
              aria-label="Open navigation menu"
            >
              <Menu className="h-5 w-5" />
            </button>
            <span className="truncate text-sm font-medium text-parivartan-muted">
              {branchLabel}
            </span>
          </div>
          <div className="flex shrink-0 items-center gap-2.5">
            <span className="rounded-full bg-parivartan-orange-light px-3 py-1 text-xs font-medium text-parivartan-orange">
              {roleLabel}
            </span>
            <SignOutButton />
          </div>
        </header>

        <main className="flex-1 p-4 sm:p-6 lg:p-8">{children}</main>
      </div>
    </div>
  );
}
