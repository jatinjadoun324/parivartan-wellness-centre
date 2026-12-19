import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/bootstrap/presentation/bootstrap_screen.dart';

/// Application route constants.
abstract final class AppRoutes {
  static const String bootstrap = '/';
}

/// Declarative router powered by GoRouter.
/// M1 will attach auth state, role (`customer` vs `coach`), and account
/// deletion redirect guards here.
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.bootstrap,
    routes: [
      GoRoute(
        path: AppRoutes.bootstrap,
        name: 'bootstrap',
        builder: (context, state) => const BootstrapScreen(),
      ),
    ],
  );
});
