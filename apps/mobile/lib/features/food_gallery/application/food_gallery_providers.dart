import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/supabase_provider.dart';
import '../../auth/application/auth_controller.dart';
import '../data/food_gallery_repository.dart';
import '../domain/food_gallery_models.dart';

final foodGalleryRepositoryProvider = Provider<FoodGalleryRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return SupabaseFoodGalleryRepository(client);
});

/// Online-only flag hook (defaults to `true`; injectable in tests to verify
/// online-only Food Gallery & Coach Feedback gating per OD-15).
final isDeviceOnlineProvider = StateProvider<bool>((ref) => true);

final myFoodGalleryEntriesProvider =
    FutureProvider.autoDispose<List<FoodGalleryEntry>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  if (!online) return const [];
  final repo = ref.watch(foodGalleryRepositoryProvider);
  final userId = ref.watch(authControllerProvider).valueOrNull?.profile?.id;
  if (repo == null || userId == null) return const [];
  return repo.fetchEntriesForCustomer(userId);
});

final myCoachFeedbackProvider =
    FutureProvider.autoDispose<List<CoachFeedbackItem>>((ref) async {
  final online = ref.watch(isDeviceOnlineProvider);
  if (!online) return const [];
  final repo = ref.watch(foodGalleryRepositoryProvider);
  final userId = ref.watch(authControllerProvider).valueOrNull?.profile?.id;
  if (repo == null || userId == null) return const [];
  return repo.fetchFeedbackForCustomer(userId);
});

final coachCustomerWellnessProvider = FutureProvider.autoDispose
    .family<List<CoachCustomerWellnessRow>, String>((ref, customerId) async {
  final online = ref.watch(isDeviceOnlineProvider);
  if (!online) return const [];
  final repo = ref.watch(foodGalleryRepositoryProvider);
  if (repo == null) return const [];
  return repo.fetchCoachWellnessSummaries(customerId);
});

final coachCustomerFoodEntriesProvider = FutureProvider.autoDispose
    .family<List<FoodGalleryEntry>, String>((ref, customerId) async {
  final online = ref.watch(isDeviceOnlineProvider);
  if (!online) return const [];
  final repo = ref.watch(foodGalleryRepositoryProvider);
  if (repo == null) return const [];
  return repo.fetchEntriesForCustomer(customerId);
});

final coachCustomerFeedbackProvider = FutureProvider.autoDispose
    .family<List<CoachFeedbackItem>, String>((ref, customerId) async {
  final online = ref.watch(isDeviceOnlineProvider);
  if (!online) return const [];
  final repo = ref.watch(foodGalleryRepositoryProvider);
  if (repo == null) return const [];
  return repo.fetchFeedbackForCustomer(customerId);
});
