import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/features/food_gallery/application/food_gallery_providers.dart';
import 'package:parivartan_mobile/features/privacy/domain/privacy_models.dart';
import 'package:parivartan_mobile/features/privacy/presentation/privacy_data_screen.dart';

void main() {
  test('canActivateAccountForAge enforces 18+ eligibility (OD-14)', () {
    expect(canActivateAccountForAge(is18PlusConfirmed: false), false);
    expect(canActivateAccountForAge(is18PlusConfirmed: true), true);
  });

  test('PrivacyCopy provides provisional English and Hindi strings (OD-17)',
      () {
    expect(PrivacyCopy.forLanguage('en').ageHeading, contains('18+'));
    expect(PrivacyCopy.forLanguage('hi').title, 'गोपनीयता और डेटा');
  });

  testWidgets('PrivacyDataScreen shows 18+, deletion SLAs, and language toggle',
      (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isDeviceOnlineProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: PrivacyDataScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Age Eligibility (18+)'), findsOneWidget);
    expect(find.textContaining('No identity documents'), findsOneWidget);
    expect(find.textContaining('90-day retention'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Delete Account'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('within 7 days'), findsOneWidget);
    expect(find.textContaining('within 30 days'), findsOneWidget);
    expect(find.textContaining('within 90 days'), findsOneWidget);

    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();
    expect(find.text('गोपनीयता और डेटा'), findsOneWidget);
  });
}
