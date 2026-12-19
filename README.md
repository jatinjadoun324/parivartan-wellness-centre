# PARIVARTAN Wellness Platform

Multi-location wellness management platform monorepo serving Customers, Coaches, Branch Admins, Organization Admins, and Organization Owners.

> **Status:** Initial workspace scaffold (M0). No customer-facing features implemented yet. All architecture specs and unresolved decisions (`OD-01`–`OD-18`) live in [`docs/`](docs/).

## Structure

```text
├── apps/
│   ├── mobile/        # Flutter + Dart + Riverpod + GoRouter + Supabase SDK (Customer & Coach)
│   └── web/           # Next.js + TypeScript + Tailwind CSS (Org/Branch Admin Dashboard)
├── supabase/
│   ├── config.toml    # Local Supabase project configuration
│   ├── migrations/    # Versioned PostgreSQL migrations (never edit applied files)
│   ├── functions/     # Deno/TypeScript Edge Functions (server-only privileged ops)
│   ├── seed/          # Synthetic dev/test seed data ONLY (never production PII)
│   └── tests/         # pgTAP SQL migration & RLS authorization tests
├── docs/              # PRD, Architecture, Schema, Permissions, Security, API, Deployment
├── .github/workflows/ # CI pipeline definitions
├── .env.example
├── .env.development.example
└── .env.staging.example
```

## Documentation

- [Master Project Rules](docs/PROJECT_RULES.md)
- [Product Requirements (PRD)](docs/PRD.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Database Schema](docs/DATABASE_SCHEMA.md)
- [Permissions Matrix](docs/PERMISSIONS.md)
- [Security Architecture](docs/SECURITY.md)
- [API Documentation](docs/API_DOCUMENTATION.md)
- [Deployment Guide](docs/DEPLOYMENT.md)

## Branch Strategy

- `main` — Stable, release-ready code (protected; PR reviews + CI required).
- `development` — Integration branch for approved features.
- `feature/<module-name>` — Individual modules branched from `development` (e.g., `feature/auth-rbac`, `feature/memberships`).
- `fix/<issue-name>` — Bug fixes.

## Local Setup Prerequisites

- Git
- Node.js 20 LTS+ & npm
- Flutter SDK (stable) & Dart (Android-first; Xcode on macOS for iOS builds)
- Supabase CLI
- Docker Desktop (for local Supabase PostgreSQL/Auth/Storage stack)
- Deno (for Edge Function linting/testing)

## Quick Start (After Installing Prerequisites)

```bash
# 1. Configure environment templates (never commit .env files)
cp .env.development.example .env.development
cp apps/web/.env.example apps/web/.env.local
cp apps/mobile/env/dev.example.json apps/mobile/env/dev.json

# 2. Start local Supabase & run migration/RLS tests
supabase start
supabase db reset
supabase test db

# 3. Web Admin Dashboard
cd apps/web
npm install
npm test
npm run build

# 4. Mobile Application
cd apps/mobile
flutter pub get
flutter analyze
flutter test
```
