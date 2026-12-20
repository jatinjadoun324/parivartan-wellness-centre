# PARIVARTAN - MASTER PROJECT RULES

## 1. Product Identity

Project: PARIVARTAN Wellness Platform

Purpose:
A multi-location wellness management system
for customers, coaches and administrators.

The application must be production-oriented,
maintainable, secure and scalable.

## 2. Technology Stack

Mobile:
- Flutter
- Dart
- Riverpod
- GoRouter
- Supabase Flutter SDK

Web:
- Next.js
- TypeScript
- Tailwind CSS
- Reusable components

Backend:
- Supabase
- PostgreSQL
- Supabase Auth
- Supabase Edge Functions
- Supabase Private Storage

Notifications:
- Firebase Cloud Messaging

Version Control:
- GitHub

## 3. Application Users

Mobile application:
- Customer
- Coach

Web application:
- Organization Owner
- Organization Admin
- Branch Admin

## 4. Multi-location Requirements

- Support multiple locations.
- Support one organization with multiple branches.
- Support branch-specific coaches and customers.
- Support customer branch transfers.
- Support organization-wide and branch-specific events.
- Enforce location access in the backend.

## 5. Membership Requirements

Support:
- Admin-created memberships.
- Online membership purchases.
- Membership renewals.
- Expiry management.
- Payment history.
- NO Refund Policy for memberships (`OD-03`: no refund workflow or `refunds` table).
- Membership status history.

Payment verification must happen server-side.

## 6. Core Features

- Authentication and profiles.
- Membership management.
- Daily wellness tracker.
- Private Food Gallery.
- Coach feedback.
- Club session bookings.
- Events and marathons.
- Exercise and yoga library.
- Healthy recipes.
- Rewards and participation points.
- Notifications.
- Business analytics.

## 7. Security Requirements

- Enforce PostgreSQL RLS.
- Never expose service-role keys.
- Use private storage for personal images.
- Validate all uploaded files.
- Enforce role and location permissions.
- Use server-side payment verification.
- Protect privileged accounts with MFA.
- Maintain audit logs.
- Implement account deletion workflows.
- Never use production customer data in development.

## 8. Coding Standards

- Strong typing.
- Modular architecture.
- Reusable components.
- Clear naming conventions.
- No unnecessary code duplication.
- No hardcoded production data.
- Database migrations for every schema change.
- Automated tests for critical operations.
- Proper error and loading states.
- Document important architectural decisions.

## 9. Design Identity

Brand: PARIVARTAN

Primary colours:
- Warm orange
- Forest green
- White
- Charcoal

Style:
- Premium
- Minimal
- Warm
- Modern
- Human-centred

Avoid generic AI-generated interfaces,
excessive gradients and unnecessary animations.

Use real, approved brand assets wherever available.

## 10. AI Development Rules

Before implementing any feature:

1. Inspect existing project files.
2. Explain the implementation plan.
3. Identify affected components.
4. Identify database changes.
5. Identify security risks.
6. Implement in small stages.
7. Run tests.
8. Inspect the result.
9. Document completion and known issues.

Never mark an untested feature as complete.

Never silently change approved architecture.
