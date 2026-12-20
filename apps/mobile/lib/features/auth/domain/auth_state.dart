/// Canonical roles matching PostgreSQL `public.app_role` enum.
enum AppRole {
  customer,
  coach,
  branchAdmin,
  orgAdmin,
  orgOwner;

  static AppRole? fromDb(String? raw) {
    return switch (raw) {
      'customer' => AppRole.customer,
      'coach' => AppRole.coach,
      'branch_admin' => AppRole.branchAdmin,
      'org_admin' => AppRole.orgAdmin,
      'org_owner' => AppRole.orgOwner,
      _ => null,
    };
  }
}

enum MobileWorkspace { customer, coach }

class UserProfile {
  const UserProfile({
    required this.id,
    required this.organizationId,
    required this.fullName,
    required this.status,
    this.homeBranchId,
    this.email,
    this.phone,
    this.preferredLanguage = 'en',
    this.timezone,
  });

  final String id;
  final String organizationId;
  final String? homeBranchId;
  final String fullName;
  final String? email;
  final String? phone;
  final String preferredLanguage;
  final String? timezone;
  final String status;

  bool get isActive => status == 'active';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      organizationId: json['organization_id'] as String,
      homeBranchId: json['home_branch_id'] as String?,
      fullName: json['full_name'] as String? ?? '',
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      preferredLanguage: json['preferred_language'] as String? ?? 'en',
      timezone: json['timezone'] as String?,
      status: json['status'] as String? ?? 'invited',
    );
  }
}

class UserRoleAssignment {
  const UserRoleAssignment({
    required this.role,
    required this.organizationId,
    required this.isActive,
    this.branchId,
  });

  final AppRole role;
  final String organizationId;
  final String? branchId;
  final bool isActive;

  factory UserRoleAssignment.fromJson(Map<String, dynamic> json) {
    final parsed = AppRole.fromDb(json['role'] as String?);
    if (parsed == null) {
      throw FormatException('Unknown role: ${json['role']}');
    }
    return UserRoleAssignment(
      role: parsed,
      organizationId: json['organization_id'] as String,
      branchId: json['branch_id'] as String?,
      isActive: json['is_active'] as bool? ?? false,
    );
  }
}

/// Read-only view model matching `public.v_coach_assigned_customers` (OD-04).
class AssignedCustomerSummary {
  const AssignedCustomerSummary({
    required this.customerId,
    required this.fullName,
    required this.status,
    required this.assignedAt,
    required this.assignmentId,
    this.branchId,
    this.preferredLanguage = 'en',
  });

  final String customerId;
  final String? branchId;
  final String fullName;
  final String preferredLanguage;
  final String status;
  final DateTime assignedAt;
  final String assignmentId;

  factory AssignedCustomerSummary.fromJson(Map<String, dynamic> json) {
    return AssignedCustomerSummary(
      customerId: json['customer_id'] as String,
      branchId: json['branch_id'] as String?,
      fullName: json['full_name'] as String? ?? 'Customer',
      preferredLanguage: json['preferred_language'] as String? ?? 'en',
      status: json['status'] as String? ?? 'active',
      assignedAt: DateTime.parse(json['assigned_at'] as String),
      assignmentId: json['assignment_id'] as String,
    );
  }
}

class MobileAuthSnapshot {
  const MobileAuthSnapshot({
    required this.isConfigured,
    required this.isAuthenticated,
    this.profile,
    this.roles = const [],
  });

  const MobileAuthSnapshot.unconfigured()
      : isConfigured = false,
        isAuthenticated = false,
        profile = null,
        roles = const [];

  const MobileAuthSnapshot.unauthenticated()
      : isConfigured = true,
        isAuthenticated = false,
        profile = null,
        roles = const [];

  final bool isConfigured;
  final bool isAuthenticated;
  final UserProfile? profile;
  final List<UserRoleAssignment> roles;

  bool get hasCustomerRole =>
      roles.any((r) => r.isActive && r.role == AppRole.customer);

  bool get hasCoachRole =>
      roles.any((r) => r.isActive && r.role == AppRole.coach);

  bool get hasAnyMobileRole =>
      (profile?.isActive ?? false) && (hasCustomerRole || hasCoachRole);

  bool get isDualRole =>
      (profile?.isActive ?? false) && hasCustomerRole && hasCoachRole;

  MobileWorkspace? get defaultWorkspace {
    if (!(profile?.isActive ?? false)) return null;
    if (hasCoachRole) return MobileWorkspace.coach;
    if (hasCustomerRole) return MobileWorkspace.customer;
    return null;
  }
}
