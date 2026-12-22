import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/features/auth/application/auth_controller.dart';
import 'package:parivartan_mobile/features/auth/domain/auth_state.dart';
import 'package:parivartan_mobile/features/coach_feedback/presentation/coach_customer_wellness_screen.dart';
import 'package:parivartan_mobile/features/food_gallery/application/food_gallery_providers.dart';
import 'package:parivartan_mobile/features/food_gallery/domain/food_gallery_models.dart';
import 'package:parivartan_mobile/features/food_gallery/presentation/food_gallery_screen.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._snapshot);

  final MobileAuthSnapshot _snapshot;

  @override
  Future<MobileAuthSnapshot> build() async => _snapshot;
}

MobileAuthSnapshot _auth(AppRole role, String userId) {
  return MobileAuthSnapshot(
    isConfigured: true,
    isAuthenticated: true,
    profile: UserProfile(
      id: userId,
      organizationId: 'org-1',
      homeBranchId: 'branch-a',
      fullName: 'Test User',
      preferredLanguage: 'en',
      status: 'active',
    ),
    roles: [
      UserRoleAssignment(
        role: role,
        organizationId: 'org-1',
        branchId: 'branch-a',
        isActive: true,
      ),
    ],
  );
}

void main() {
  test('validateFoodPhotoCandidate enforces 5/day, 8 MB, and JPEG/PNG/WebP',
      () {
    expect(
      validateFoodPhotoCandidate(
        mimeType: 'image/jpeg',
        sizeBytes: maxFoodPhotoBytes,
        usedToday: 4,
      ).ok,
      true,
    );
    expect(
      validateFoodPhotoCandidate(
        mimeType: 'image/jpeg',
        sizeBytes: 1024,
        usedToday: 5,
      ).ok,
      false,
    );
    expect(
      validateFoodPhotoCandidate(
        mimeType: 'image/svg+xml',
        sizeBytes: 1024,
        usedToday: 0,
      ).ok,
      false,
    );
    expect(
      validateFoodPhotoCandidate(
        mimeType: 'image/png',
        sizeBytes: maxFoodPhotoBytes + 1,
        usedToday: 0,
      ).ok,
      false,
    );
  });

  testWidgets('FoodGalleryScreen shows privacy banner and online-only notice',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(_auth(AppRole.customer, 'cust-1')),
          ),
          foodGalleryRepositoryProvider.overrideWithValue(null),
          isDeviceOnlineProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: FoodGalleryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('90 days'), findsOneWidget);
    expect(find.textContaining('never used for AI model training'),
        findsOneWidget);
    expect(find.textContaining('Branch Admins'), findsOneWidget);
    expect(find.text('Online connection required'), findsOneWidget);
  });

  testWidgets('CoachCustomerWellnessScreen displays supportive coaching prompt',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(_auth(AppRole.coach, 'coach-1')),
          ),
          foodGalleryRepositoryProvider.overrideWithValue(null),
          isDeviceOnlineProvider.overrideWith((ref) => true),
        ],
        child: const MaterialApp(
          home: CoachCustomerWellnessScreen(
            customerId: 'cust-1',
            customerName: 'Customer One',
            branchId: 'branch-a',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('supportive, educational guidance'),
      findsOneWidget,
    );
    expect(find.textContaining('calorie'), findsNothing);
    expect(find.text('Customer One'), findsOneWidget);
  });
}
