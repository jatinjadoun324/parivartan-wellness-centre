import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/app/parivartan_app.dart';
import 'package:parivartan_mobile/core/config/app_config.dart';
import 'package:parivartan_mobile/core/errors/app_failure.dart';
import 'package:parivartan_mobile/core/network/supabase_provider.dart';
import 'package:parivartan_mobile/shared/widgets/state_views.dart';

void main() {
  testWidgets('ParivartanApp renders M0 bootstrap screen', (tester) async {
    const testConfig = AppConfig(
      environment: AppEnvironment.development,
      supabaseUrl: '',
      supabaseAnonKey: '',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(testConfig),
        ],
        child: const ParivartanApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PARIVARTAN'), findsOneWidget);
    expect(find.text('Mobile Workspace Ready'), findsOneWidget);
    expect(find.text('Android-First & iOS-Ready'), findsOneWidget);
  });

  testWidgets('ParivartanErrorView renders sanitized message and retry button',
      (tester) async {
    var retried = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ParivartanErrorView(
            failure: const NetworkFailure(),
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(
      find.text('Unable to connect. Please check your internet connection.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Try Again'));
    expect(retried, isTrue);
  });
}
