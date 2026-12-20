import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parivartan_mobile/features/auth/application/auth_controller.dart';
import 'package:parivartan_mobile/features/auth/domain/auth_state.dart';
import 'package:parivartan_mobile/features/auth/presentation/login_screen.dart';
import 'package:parivartan_mobile/features/coach_workspace/presentation/coach_customers_screen.dart';

void main() {
  testWidgets('LoginScreen is invite-only with no public sign-up option',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.byKey(const Key('login_email_field')), findsOneWidget);
    expect(find.byKey(const Key('login_password_field')), findsOneWidget);
    expect(find.textContaining('Invite-only'), findsOneWidget);
    expect(find.textContaining('Sign Up'), findsNothing);
    expect(find.textContaining('Register'), findsNothing);
    expect(find.textContaining('Create Account'), findsNothing);
  });

  testWidgets('CoachCustomersScreen renders only returned assigned customers',
      (tester) async {
    final assigned = [
      AssignedCustomerSummary(
        customerId: 'c1',
        branchId: 'b1',
        fullName: 'Assigned Customer A1',
        status: 'active',
        assignedAt: DateTime.utc(2026, 12, 1),
        assignmentId: 'a1',
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          assignedCustomersProvider.overrideWith((ref) async => assigned),
        ],
        child: const MaterialApp(home: CoachCustomersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Assigned Customer A1'), findsOneWidget);
    expect(find.text('No Assigned Customers Yet'), findsNothing);
  });

  testWidgets(
      'CoachCustomersScreen shows empty state when no assignments exist',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          assignedCustomersProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: CoachCustomersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No Assigned Customers Yet'), findsOneWidget);
  });
}
