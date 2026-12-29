import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/assistant/presentation/assistant_screen.dart';
import '../features/auth/presentation/account_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/shipments/presentation/create_shipment_screen.dart';
import '../features/shipments/presentation/shipment_detail_screen.dart';
import '../features/shipments/presentation/shipments_screen.dart';
import '../features/tracking/presentation/tracking_screen.dart';
import 'home_shell.dart';
import 'providers.dart';

abstract final class Routes {
  static const signIn = '/sign-in';
  static const register = '/register';

  /// Public tracking for people without an account.
  static const track = '/track';
  static const shipments = '/shipments';
  static const newShipment = '/shipments/new';
  static const tracking = '/tracking';
  static const assistant = '/assistant';
  static const account = '/account';

  static String shipment(String id) => '/shipments/view/$id';
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref
    ..onDispose(refresh.dispose)
    ..listen(currentUserProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    initialLocation: Routes.shipments,
    refreshListenable: refresh,
    redirect: (context, state) {
      final user = ref.read(currentUserProvider);
      const open = {Routes.signIn, Routes.register, Routes.track};
      final isOpen = open.contains(state.matchedLocation);
      if (user == null) return isOpen ? null : Routes.signIn;
      if (isOpen) return Routes.shipments;
      if (state.matchedLocation == Routes.assistant &&
          !user.role.isOperations) {
        return Routes.shipments;
      }
      if (state.matchedLocation == Routes.newShipment &&
          !user.role.canCreateShipments) {
        return Routes.shipments;
      }
      return null;
    },
    routes: [
      GoRoute(path: Routes.signIn, builder: (_, _) => const SignInScreen()),
      GoRoute(path: Routes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(path: Routes.track, builder: (_, _) => const TrackingScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.shipments,
                builder: (_, _) => const ShipmentsScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (_, _) => const CreateShipmentScreen(),
                  ),
                  GoRoute(
                    path: 'view/:id',
                    builder: (_, state) =>
                        ShipmentDetailScreen(id: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.tracking,
                builder: (_, _) => const TrackingScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.assistant,
                builder: (_, _) => const AssistantScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.account,
                builder: (_, _) => const AccountScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
