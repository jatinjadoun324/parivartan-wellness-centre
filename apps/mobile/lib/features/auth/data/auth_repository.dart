import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/auth_state.dart';

/// Repository contract for invite-only mobile authentication and safe profile updates.
/// Notice there is intentionally NO public `signUp` method (OD-07).
abstract interface class AuthRepository {
  Future<MobileAuthSnapshot> loadSession();

  Future<MobileAuthSnapshot> signInWithPassword({
    required String email,
    required String password,
  });

  Future<void> requestPasswordReset(String email);

  Future<void> signOut();

  Future<UserProfile> updateSafeProfile({
    required String userId,
    required String fullName,
    String? phone,
    required String preferredLanguage,
    String? timezone,
  });

  Future<List<AssignedCustomerSummary>> fetchAssignedCustomers();
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<MobileAuthSnapshot> loadSession() async {
    final user = _client.auth.currentUser;
    if (user == null) return const MobileAuthSnapshot.unauthenticated();

    final profileRow =
        await _client.from('profiles').select().eq('id', user.id).maybeSingle();

    if (profileRow == null) {
      return const MobileAuthSnapshot(
        isConfigured: true,
        isAuthenticated: true,
      );
    }

    final profile = UserProfile.fromJson(profileRow);
    final roleRows = await _client
        .from('user_role_assignments')
        .select('role, organization_id, branch_id, is_active')
        .eq('user_id', user.id)
        .eq('is_active', true);

    final roles = roleRows
        .map<UserRoleAssignment>(UserRoleAssignment.fromJson)
        .toList(growable: false);

    return MobileAuthSnapshot(
      isConfigured: true,
      isAuthenticated: true,
      profile: profile,
      roles: roles,
    );
  }

  @override
  Future<MobileAuthSnapshot> signInWithPassword({
    required String email,
    required String password,
  }) async {
    await _client.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
    return loadSession();
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    await _client.auth.resetPasswordForEmail(email.trim().toLowerCase());
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  @override
  Future<UserProfile> updateSafeProfile({
    required String userId,
    required String fullName,
    String? phone,
    required String preferredLanguage,
    String? timezone,
  }) async {
    // Only safe columns permitted by PostgreSQL column-level GRANT UPDATE.
    final updated = await _client
        .from('profiles')
        .update({
          'full_name': fullName.trim(),
          'phone': (phone?.trim().isEmpty ?? true) ? null : phone!.trim(),
          'preferred_language': preferredLanguage,
          'timezone':
              (timezone?.trim().isEmpty ?? true) ? null : timezone!.trim(),
        })
        .eq('id', userId)
        .select()
        .single();

    return UserProfile.fromJson(updated);
  }

  @override
  Future<List<AssignedCustomerSummary>> fetchAssignedCustomers() async {
    // Backed by SECURITY INVOKER view + PostgreSQL RLS (OD-04: assigned-only).
    final rows = await _client
        .from('v_coach_assigned_customers')
        .select()
        .order('assigned_at', ascending: false);

    return rows
        .map<AssignedCustomerSummary>(AssignedCustomerSummary.fromJson)
        .toList(growable: false);
  }
}
