import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/supabase_provider.dart';
import '../../wellness_tracker/data/wellness_local_store.dart';
import '../data/auth_repository.dart';
import '../domain/auth_state.dart';

final authRepositoryProvider = Provider<AuthRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return SupabaseAuthRepository(client);
});

final activeWorkspaceProvider = StateProvider<MobileWorkspace?>((ref) => null);

class AuthController extends AsyncNotifier<MobileAuthSnapshot> {
  @override
  Future<MobileAuthSnapshot> build() async {
    final repo = ref.watch(authRepositoryProvider);
    if (repo == null) return const MobileAuthSnapshot.unconfigured();
    return repo.loadSession();
  }

  Future<AppFailure?> signIn({
    required String email,
    required String password,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    if (repo == null) {
      return const ValidationFailure('Supabase is not configured yet.');
    }

    state = const AsyncLoading();
    try {
      final snapshot = await repo.signInWithPassword(
        email: email,
        password: password,
      );
      ref.read(activeWorkspaceProvider.notifier).state =
          snapshot.defaultWorkspace;
      state = AsyncData(snapshot);
      return null;
    } catch (error) {
      state = const AsyncData(MobileAuthSnapshot.unauthenticated());
      return mapErrorToFailure(error);
    }
  }

  Future<AppFailure?> requestPasswordReset(String email) async {
    final repo = ref.read(authRepositoryProvider);
    if (repo == null) {
      return const ValidationFailure('Supabase is not configured yet.');
    }
    try {
      await repo.requestPasswordReset(email);
      return null;
    } catch (error) {
      return mapErrorToFailure(error);
    }
  }

  Future<void> signOut() async {
    final userId = state.valueOrNull?.profile?.id;
    final store = ref.read(wellnessLocalStoreProvider);
    if (userId != null) {
      await store.wipeUser(userId);
    } else {
      await store.wipeAll();
    }

    final repo = ref.read(authRepositoryProvider);
    if (repo != null) {
      await repo.signOut();
    }
    ref.read(activeWorkspaceProvider.notifier).state = null;
    state = const AsyncData(MobileAuthSnapshot.unauthenticated());
  }

  Future<AppFailure?> updateProfile({
    required String fullName,
    String? phone,
    required String preferredLanguage,
    String? timezone,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final current = state.valueOrNull;
    final profile = current?.profile;
    if (repo == null || current == null || profile == null) {
      return const AuthFailure();
    }

    try {
      final updated = await repo.updateSafeProfile(
        userId: profile.id,
        fullName: fullName,
        phone: phone,
        preferredLanguage: preferredLanguage,
        timezone: timezone,
      );
      state = AsyncData(
        MobileAuthSnapshot(
          isConfigured: current.isConfigured,
          isAuthenticated: current.isAuthenticated,
          profile: updated,
          roles: current.roles,
        ),
      );
      return null;
    } catch (error) {
      return mapErrorToFailure(error);
    }
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, MobileAuthSnapshot>(
  AuthController.new,
);

/// Assigned customers for the logged-in coach (strictly RLS-filtered, OD-04).
final assignedCustomersProvider =
    FutureProvider.autoDispose<List<AssignedCustomerSummary>>((ref) async {
  final repo = ref.watch(authRepositoryProvider);
  if (repo == null) return const [];
  return repo.fetchAssignedCustomers();
});
