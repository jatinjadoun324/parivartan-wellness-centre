import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/supabase_provider.dart';
import '../data/membership_repository.dart';
import '../domain/membership_models.dart';

final membershipRepositoryProvider = Provider<MembershipRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return SupabaseMembershipRepository(client);
});

final myMembershipsProvider =
    FutureProvider.autoDispose<List<MembershipSummary>>((ref) async {
  final repo = ref.watch(membershipRepositoryProvider);
  if (repo == null) return const [];
  return repo.fetchMyMemberships();
});

final availablePlansProvider =
    FutureProvider.autoDispose<List<MembershipPlan>>((ref) async {
  final repo = ref.watch(membershipRepositoryProvider);
  if (repo == null) return const [];
  return repo.fetchAvailablePlans();
});

final myReceiptsProvider =
    FutureProvider.autoDispose<List<PaymentReceipt>>((ref) async {
  final repo = ref.watch(membershipRepositoryProvider);
  if (repo == null) return const [];
  return repo.fetchMyReceipts();
});
