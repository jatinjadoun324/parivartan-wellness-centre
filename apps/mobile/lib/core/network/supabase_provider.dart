import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

/// Exposes the initialized Supabase client once [initializeSupabase] succeeds.
/// Returns `null` when running in unconfigured M0/widget-test mode.
final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  final config = ref.watch(appConfigProvider);
  if (!config.isConfigured) return null;
  return Supabase.instance.client;
});

Future<void> initializeSupabase(AppConfig config) async {
  if (!config.isConfigured) return;

  await Supabase.initialize(
    url: config.supabaseUrl,
    publishableKey: config.supabaseAnonKey,
  );
}
