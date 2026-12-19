# PARIVARTAN Mobile App (`apps/mobile`)

Flutter application for **Customers** and **Coaches** (Android-first, iOS-compatible).

## Feature Modules (M1–M6)
Placeholder module directories under `lib/features/` align with `docs/ARCHITECTURE.md`:
- `auth`, `profile`, `memberships`, `wellness_tracker`, `food_gallery`, `coach_feedback`, `sessions`, `events`, `exercise_library`, `recipes`, `rewards`, `notifications`, `coach_workspace`.

## Native Platform Runners (`android/` & `ios/`)
Native Android and iOS runner projects are generated under `android/` and `ios/` with package/bundle identifier `com.parivartan.parivartan_mobile` (verify final store bundle IDs before release).

## Environment Files
```bash
cp env/dev.example.json env/dev.json
cp env/staging.example.json env/staging.json
```

## Run & Test
```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter run --dart-define-from-file=env/dev.json
```
