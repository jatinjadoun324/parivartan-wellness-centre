import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/domain/auth_state.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/unauthorized_screen.dart';
import '../../features/bootstrap/presentation/bootstrap_screen.dart';
import '../../features/bootstrap/presentation/customer_home_screen.dart';
import '../../features/coach_feedback/presentation/coach_customer_wellness_screen.dart';
import '../../features/coach_workspace/presentation/coach_customers_screen.dart';
import '../../features/events/presentation/events_screen.dart';
import '../../features/exercise_library/presentation/content_libraries_screen.dart';
import '../../features/food_gallery/presentation/food_gallery_screen.dart';
import '../../features/memberships/presentation/memberships_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/privacy/presentation/privacy_data_screen.dart';
import '../../features/profile/presentation/branch_transfer_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/rewards/presentation/rewards_screen.dart';
import '../../features/sessions/presentation/sessions_screen.dart';
import '../../features/wellness_tracker/presentation/wellness_tracker_screen.dart';

/// Application route constants.
abstract final class AppRoutes {
  static const String bootstrap = '/';
  static const String login = '/login';
  static const String unauthorized = '/unauthorized';
  static const String customerHome = '/customer';
  static const String coachHome = '/coach';
  static const String profile = '/profile';
  static const String memberships = '/memberships';
  static const String wellness = '/wellness';
  static const String foodGallery = '/food-gallery';
  static const String sessions = '/sessions';
  static const String events = '/events';
  static const String rewards = '/rewards';
  static const String notifications = '/notifications';
  static const String privacy = '/privacy';
  static const String branchTransfer = '/branch-transfer';
  static const String content = '/content';
  static const String coachCustomerWellness =
      '/coach/customer/:customerId/wellness';
}

/// Declarative GoRouter reacting to Supabase Auth state and active mobile role
/// (`customer` vs `coach`, with switcher for dual-role users).
final appRouterProvider = Provider<GoRouter>((ref) {
  final authAsync = ref.watch(authControllerProvider);
  final activeWorkspace = ref.watch(activeWorkspaceProvider);

  return GoRouter(
    initialLocation: AppRoutes.bootstrap,
    redirect: (context, state) {
      final location = state.matchedLocation;

      if (authAsync.isLoading) return null;

      final snapshot = authAsync.valueOrNull;
      if (snapshot == null || !snapshot.isConfigured) {
        return location == AppRoutes.bootstrap ? null : AppRoutes.bootstrap;
      }

      if (!snapshot.isAuthenticated) {
        return location == AppRoutes.login ? null : AppRoutes.login;
      }

      if (!snapshot.hasAnyMobileRole) {
        return location == AppRoutes.unauthorized
            ? null
            : AppRoutes.unauthorized;
      }

      final workspace = activeWorkspace ?? snapshot.defaultWorkspace;
      final targetHome = workspace == MobileWorkspace.coach
          ? AppRoutes.coachHome
          : AppRoutes.customerHome;

      if (location == AppRoutes.profile ||
          location == AppRoutes.content ||
          location == AppRoutes.notifications ||
          location == AppRoutes.privacy ||
          (location == AppRoutes.memberships && snapshot.hasCustomerRole) ||
          (location == AppRoutes.wellness && snapshot.hasCustomerRole) ||
          (location == AppRoutes.foodGallery && snapshot.hasCustomerRole) ||
          (location == AppRoutes.sessions && snapshot.hasCustomerRole) ||
          (location == AppRoutes.events && snapshot.hasCustomerRole) ||
          (location == AppRoutes.rewards && snapshot.hasCustomerRole) ||
          (location == AppRoutes.branchTransfer && snapshot.hasCustomerRole) ||
          (location.startsWith('/coach/customer/') && snapshot.hasCoachRole)) {
        return null;
      }
      if (location == AppRoutes.login ||
          location == AppRoutes.bootstrap ||
          location == AppRoutes.unauthorized) {
        return targetHome;
      }

      if (location == AppRoutes.coachHome && !snapshot.hasCoachRole) {
        return AppRoutes.customerHome;
      }
      if (location == AppRoutes.customerHome && !snapshot.hasCustomerRole) {
        return AppRoutes.coachHome;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.bootstrap,
        name: 'bootstrap',
        builder: (context, state) => const BootstrapScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.unauthorized,
        name: 'unauthorized',
        builder: (context, state) => const UnauthorizedMobileScreen(),
      ),
      GoRoute(
        path: AppRoutes.customerHome,
        name: 'customerHome',
        builder: (context, state) => const CustomerHomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.coachHome,
        name: 'coachHome',
        builder: (context, state) => const CoachCustomersScreen(),
      ),
      GoRoute(
        path: AppRoutes.profile,
        name: 'profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.memberships,
        name: 'memberships',
        builder: (context, state) => const MembershipsScreen(),
      ),
      GoRoute(
        path: AppRoutes.wellness,
        name: 'wellness',
        builder: (context, state) => const WellnessTrackerScreen(),
      ),
      GoRoute(
        path: AppRoutes.foodGallery,
        name: 'foodGallery',
        builder: (context, state) => const FoodGalleryScreen(),
      ),
      GoRoute(
        path: AppRoutes.sessions,
        name: 'sessions',
        builder: (context, state) => const SessionsScreen(),
      ),
      GoRoute(
        path: AppRoutes.events,
        name: 'events',
        builder: (context, state) => const EventsScreen(),
      ),
      GoRoute(
        path: AppRoutes.rewards,
        name: 'rewards',
        builder: (context, state) => const RewardsScreen(),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        name: 'notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: AppRoutes.privacy,
        name: 'privacy',
        builder: (context, state) => const PrivacyDataScreen(),
      ),
      GoRoute(
        path: AppRoutes.branchTransfer,
        name: 'branchTransfer',
        builder: (context, state) => const BranchTransferScreen(),
      ),
      GoRoute(
        path: AppRoutes.content,
        name: 'content',
        builder: (context, state) => const ContentLibrariesScreen(),
      ),
      GoRoute(
        path: AppRoutes.coachCustomerWellness,
        name: 'coachCustomerWellness',
        builder: (context, state) {
          final customerId = state.pathParameters['customerId']!;
          final extra = state.extra as Map<String, String?>?;
          return CoachCustomerWellnessScreen(
            customerId: customerId,
            customerName: extra?['name'] ?? 'Assigned Customer',
            branchId: extra?['branchId'],
          );
        },
      ),
    ],
  );
});
