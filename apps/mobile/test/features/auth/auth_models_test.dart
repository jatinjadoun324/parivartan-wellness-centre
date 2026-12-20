import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/features/auth/domain/auth_state.dart';

void main() {
  const orgId = '00000000-0000-4000-8000-000000000001';
  const branchId = '00000000-0000-4000-8000-000000000101';

  const activeProfile = UserProfile(
    id: 'u1',
    organizationId: orgId,
    homeBranchId: branchId,
    fullName: 'Test User',
    status: 'active',
  );

  test('MobileAuthSnapshot denies inactive/invited profiles even with roles',
      () {
    const invitedProfile = UserProfile(
      id: 'u1',
      organizationId: orgId,
      homeBranchId: branchId,
      fullName: 'Invited User',
      status: 'invited',
    );
    const snapshot = MobileAuthSnapshot(
      isConfigured: true,
      isAuthenticated: true,
      profile: invitedProfile,
      roles: [
        UserRoleAssignment(
          role: AppRole.customer,
          organizationId: orgId,
          branchId: branchId,
          isActive: true,
        ),
      ],
    );

    expect(snapshot.hasAnyMobileRole, isFalse);
    expect(snapshot.defaultWorkspace, isNull);
  });

  test('MobileAuthSnapshot detects admin-only user lacking mobile role', () {
    const snapshot = MobileAuthSnapshot(
      isConfigured: true,
      isAuthenticated: true,
      profile: activeProfile,
      roles: [
        UserRoleAssignment(
          role: AppRole.branchAdmin,
          organizationId: orgId,
          branchId: branchId,
          isActive: true,
        ),
      ],
    );

    expect(snapshot.hasAnyMobileRole, isFalse);
  });

  test('MobileAuthSnapshot supports dual-role coach + customer', () {
    const snapshot = MobileAuthSnapshot(
      isConfigured: true,
      isAuthenticated: true,
      profile: activeProfile,
      roles: [
        UserRoleAssignment(
          role: AppRole.customer,
          organizationId: orgId,
          branchId: branchId,
          isActive: true,
        ),
        UserRoleAssignment(
          role: AppRole.coach,
          organizationId: orgId,
          branchId: branchId,
          isActive: true,
        ),
      ],
    );

    expect(snapshot.isDualRole, isTrue);
    expect(snapshot.defaultWorkspace, MobileWorkspace.coach);
  });
}
