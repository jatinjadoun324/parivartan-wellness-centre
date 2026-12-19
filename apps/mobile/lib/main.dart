import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/parivartan_app.dart';
import 'core/config/app_config.dart';
import 'core/network/supabase_provider.dart';

Future<void> main() async {
  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      FlutterError.onError = (details) {
        FlutterError.presentError(details);
        if (kDebugMode) {
          debugPrint('FlutterError: ${details.exceptionAsString()}');
        }
      };

      final config = AppConfig.fromEnvironment();
      await initializeSupabase(config);

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(config),
          ],
          child: const ParivartanApp(),
        ),
      );
    },
    (error, stack) {
      if (kDebugMode) {
        debugPrint('Uncaught zone error: $error\n$stack');
      }
      // M6: Forward sanitized error reports to approved observability provider.
    },
  );
}
