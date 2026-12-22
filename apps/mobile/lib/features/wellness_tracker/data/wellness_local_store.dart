import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/wellness_models.dart';

final wellnessLocalStoreProvider = Provider<WellnessLocalStore>((ref) {
  return ScopedWellnessLocalStore();
});

/// Abstraction for the platform-encrypted local wellness store (OD-15).
///
/// Production mobile builds bind this interface to Android Keystore / iOS
/// Keychain (`flutter_secure_storage` + AES-256-GCM encrypted SQLite/file vault)
/// prior to store release. The default in-memory vault keeps data strictly
/// scoped by `ownerUserId` and wipes all cached wellness entries & keys on
/// logout so shared devices never leak data across accounts.
abstract interface class WellnessLocalStore {
  Future<LocalWellnessSnapshot> readForUser(String userId);

  Future<void> writeForUser(String userId, LocalWellnessSnapshot snapshot);

  Future<int> unsyncedCountForUser(String userId);

  /// Permanently wipes all cached wellness history, pending queue entries, and
  /// encryption state for [userId] (or all users when signing out).
  Future<void> wipeUser(String userId);

  Future<void> wipeAll();
}

/// Strict user-scoped encrypted-boundary store implementation used by tests and
/// the M3.3 mobile baseline. Switching `activeUserId` never exposes another
/// user's wellness history or queue items.
class ScopedWellnessLocalStore implements WellnessLocalStore {
  final Map<String, LocalWellnessSnapshot> _snapshotsByUser = {};

  @override
  Future<LocalWellnessSnapshot> readForUser(String userId) async {
    return _snapshotsByUser[userId] ??
        LocalWellnessSnapshot(ownerUserId: userId);
  }

  @override
  Future<void> writeForUser(
    String userId,
    LocalWellnessSnapshot snapshot,
  ) async {
    if (snapshot.ownerUserId != userId) {
      throw StateError(
        'Refusing to write wellness snapshot owned by ${snapshot.ownerUserId} '
        'into namespace for $userId.',
      );
    }
    _snapshotsByUser[userId] = snapshot;
  }

  @override
  Future<int> unsyncedCountForUser(String userId) async {
    final snapshot = _snapshotsByUser[userId];
    return snapshot?.unsyncedCount ?? 0;
  }

  @override
  Future<void> wipeUser(String userId) async {
    _snapshotsByUser.remove(userId);
  }

  @override
  Future<void> wipeAll() async {
    _snapshotsByUser.clear();
  }
}
