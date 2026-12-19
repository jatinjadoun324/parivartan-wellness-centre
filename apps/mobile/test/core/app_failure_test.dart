import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/core/config/app_config.dart';
import 'package:parivartan_mobile/core/errors/app_failure.dart';

void main() {
  group('AppConfig', () {
    test('parses environment strings safely with development fallback', () {
      expect(
        AppEnvironment.fromString('staging'),
        AppEnvironment.staging,
      );
      expect(
        AppEnvironment.fromString('production'),
        AppEnvironment.production,
      );
      expect(
        AppEnvironment.fromString('unknown'),
        AppEnvironment.development,
      );
    });

    test('treats placeholder anon key as unconfigured', () {
      const config = AppConfig(
        environment: AppEnvironment.development,
        supabaseUrl: 'http://10.0.2.2:54321',
        supabaseAnonKey: 'YOUR_LOCAL_DEV_SUPABASE_ANON_KEY',
      );
      expect(config.isConfigured, isFalse);
    });
  });

  group('mapErrorToFailure', () {
    test('maps network errors to NetworkFailure', () {
      final failure = mapErrorToFailure(Exception('SocketException: offline'));
      expect(failure, isA<NetworkFailure>());
    });

    test('maps jwt errors to AuthFailure', () {
      final failure = mapErrorToFailure(Exception('Invalid JWT expired'));
      expect(failure, isA<AuthFailure>());
    });

    test('maps permission errors to PermissionFailure', () {
      final failure = mapErrorToFailure(Exception('403 Forbidden'));
      expect(failure, isA<PermissionFailure>());
    });

    test('preserves existing AppFailure instances', () {
      const original = ValidationFailure('Invalid input');
      expect(mapErrorToFailure(original), same(original));
    });
  });
}
