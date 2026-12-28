import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:wallet_unsaac/core/router/app_routes.dart';
import 'package:wallet_unsaac/core/router/auth_redirect.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_bloc.dart';
import 'package:wallet_unsaac/features/auth/presentation/pages/auth_page.dart';
import 'package:wallet_unsaac/features/auth/presentation/pages/profile_page.dart';
import 'package:wallet_unsaac/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:wallet_unsaac/features/navigation/presentation/widgets/home_shell.dart';
import 'package:wallet_unsaac/features/wallet/presentation/pages/movement_form_page.dart';
import 'package:wallet_unsaac/features/wallet/presentation/pages/wallet_home_page.dart';

/// Construye el enrutador de la aplicación.
///
/// - Las rutas públicas (`/login`, `/register`) están fuera del shell.
/// - Las rutas privadas viven en un `StatefulShellRoute.indexedStack` con tres
///   ramas: billetera, panel y perfil.
/// - El formulario de movimientos se abre en la pila raíz, a pantalla completa.
/// - `refreshListenable` vuelve a evaluar [authRedirect] cada vez que cambia la
///   sesión, de modo que un cierre de sesión expulsa al usuario del área
///   privada sin que ninguna pantalla tenga que navegar manualmente.
GoRouter createAppRouter({
  required AuthBloc authBloc,
  Listenable? refreshListenable,
}) {
  return GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: refreshListenable,
    debugLogDiagnostics: false,
    redirect: (context, state) => authRedirect(
      state: authBloc.state,
      location: state.matchedLocation,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const AuthPage(isRegister: false),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const AuthPage(isRegister: true),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.wallet,
                builder: (context, state) => const WalletHomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (context, state) => const DashboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.movementNew,
        builder: (context, state) => const MovementFormPage(),
      ),
      GoRoute(
        path: AppRoutes.movementPattern,
        builder: (context, state) => MovementFormPage(
          movementId: state.pathParameters['id'],
        ),
      ),
    ],
  );
}
