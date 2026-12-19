/// Compile-time environment configuration loaded via `--dart-define-from-file`.
///
/// Only client-safe public values are allowed here.
/// NEVER pass `SUPABASE_SERVICE_ROLE_KEY`, payment secrets, or FCM server keys.
enum AppEnvironment {
  development,
  staging,
  production;

  static AppEnvironment fromString(String raw) {
    return switch (raw.toLowerCase()) {
      'staging' => AppEnvironment.staging,
      'production' => AppEnvironment.production,
      _ => AppEnvironment.development,
    };
  }
}

class AppConfig {
  const AppConfig({
    required this.environment,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
  });

  final AppEnvironment environment;
  final String supabaseUrl;
  final String supabaseAnonKey;

  bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseAnonKey.startsWith('YOUR_');

  factory AppConfig.fromEnvironment() {
    const rawEnv =
        String.fromEnvironment('APP_ENV', defaultValue: 'development');
    const url = String.fromEnvironment('SUPABASE_URL');
    const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

    return AppConfig(
      environment: AppEnvironment.fromString(rawEnv),
      supabaseUrl: url,
      supabaseAnonKey: anonKey,
    );
  }
}
