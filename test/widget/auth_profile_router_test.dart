import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wallet_unsaac/app.dart';
import 'package:wallet_unsaac/app_dependencies.dart';
import 'package:wallet_unsaac/core/router/app_routes.dart';
import 'package:wallet_unsaac/core/theme/theme_cubit.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/auth_error_mapper.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:wallet_unsaac/features/auth/domain/entities/app_user.dart';
import 'package:wallet_unsaac/features/auth/domain/errors/auth_exception.dart';
import 'package:wallet_unsaac/features/auth/domain/repositories/auth_repository.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_bloc.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_event.dart';
import 'package:wallet_unsaac/features/auth/presentation/pages/profile_page.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/in_memory_wallet_repository.dart';
import 'package:wallet_unsaac/features/weather/data/repositories/demo_weather_repository.dart';

void main() {
  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('ProfilePage · sesión, tema y cierre de sesión', () {
    testWidgets(
      'muestra correo/UID autenticado, alterna ThemeCubit y cierra sesión expulsando a /login',
      (tester) async {
        configureViewport(tester);

        final authRepository = DemoAuthRepository(latency: Duration.zero);
        addTearDown(authRepository.dispose);
        final user = await authRepository.signIn(
          email: DemoAuthRepository.demoEmail,
          password: DemoAuthRepository.demoPassword,
        );

        final router = GoRouter(
          initialLocation: AppRoutes.profile,
          routes: [
            GoRoute(
              path: AppRoutes.profile,
              builder: (context, state) => const ProfilePage(),
            ),
            GoRoute(
              path: AppRoutes.login,
              builder: (context, state) =>
                  const Scaffold(body: Center(child: Text('Pantalla Login'))),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<AuthBloc>(
                create: (_) =>
                    AuthBloc(repository: authRepository)
                      ..add(const AuthStarted()),
              ),
              BlocProvider<ThemeCubit>(create: (_) => ThemeCubit()),
            ],
            child: BlocBuilder<ThemeCubit, ThemeMode>(
              builder: (context, mode) =>
                  MaterialApp.router(themeMode: mode, routerConfig: router),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final themeCubit = tester
            .element(find.byType(ProfilePage))
            .read<ThemeCubit>();

        expect(find.text('Perfil'), findsOneWidget);
        expect(find.text(user.email), findsOneWidget);
        expect(find.text('UID: ${user.uid}'), findsOneWidget);
        expect(themeCubit.state, ThemeMode.light);

        // Activa tema oscuro y vuelve a tema claro con SwitchListTile.
        final themeSwitch = find.widgetWithText(SwitchListTile, 'Tema oscuro');
        expect(themeSwitch, findsOneWidget);

        await tester.tap(themeSwitch);
        await tester.pumpAndSettle();
        expect(themeCubit.state, ThemeMode.dark);

        await tester.tap(themeSwitch);
        await tester.pumpAndSettle();
        expect(themeCubit.state, ThemeMode.light);

        // Cierra sesión y verifica expulsión a /login.
        await tester.tap(find.byKey(const ValueKey('sign-out')));
        await tester.pumpAndSettle();

        expect(find.text('Pantalla Login'), findsOneWidget);
        expect(authRepository.currentUser, isNull);
      },
    );

    testWidgets(
      'muestra SnackBar de error si falla el cierre de sesión y respaldo sin sesión activa',
      (tester) async {
        configureViewport(tester);

        final authRepository = _FailingSignOutAuthRepository(
          initialUser: const AppUser(
            uid: 'uid-err-1',
            email: 'perfil@unsaac.edu.pe',
          ),
        );
        final router = GoRouter(
          initialLocation: AppRoutes.profile,
          routes: [
            GoRoute(
              path: AppRoutes.profile,
              builder: (context, state) => const ProfilePage(),
            ),
            GoRoute(
              path: AppRoutes.login,
              builder: (context, state) =>
                  const Scaffold(body: Center(child: Text('Pantalla Login'))),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<AuthBloc>(
                create: (_) =>
                    AuthBloc(repository: authRepository)
                      ..add(const AuthStarted()),
              ),
              BlocProvider<ThemeCubit>(create: (_) => ThemeCubit()),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('perfil@unsaac.edu.pe'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('sign-out')));
        await tester.pumpAndSettle();

        expect(find.text(AuthErrorMessages.network), findsOneWidget);
        expect(find.text('Sin sesión activa'), findsOneWidget);
        expect(find.text('UID: —'), findsOneWidget);
      },
    );
  });

  group('WalletApp · flujo reactivo completo', () {
    testWidgets(
      'a) restaura sesión automáticamente si el usuario ya está autenticado y aterriza en /wallet sin pasar por /login',
      (tester) async {
        configureViewport(tester);

        final authRepository = DemoAuthRepository(latency: Duration.zero);
        final walletRepository = InMemoryWalletRepository(
          latency: Duration.zero,
        );
        addTearDown(authRepository.dispose);
        addTearDown(walletRepository.dispose);

        await authRepository.signIn(
          email: DemoAuthRepository.demoEmail,
          password: DemoAuthRepository.demoPassword,
        );

        final dependencies = AppDependencies.demo(
          authRepository: authRepository,
          walletRepository: walletRepository,
          weatherRepository: const DemoWeatherRepository(
            latency: Duration.zero,
          ),
        );

        await tester.pumpWidget(WalletApp(dependencies: dependencies));
        await tester.pumpAndSettle();

        expect(find.text('Inicia sesión'), findsNothing);
        expect(find.text('Saldo disponible'), findsOneWidget);
        expect(find.text('Movimientos recientes'), findsOneWidget);
        expect(find.text('Sueldo de prácticas'), findsOneWidget);
      },
    );

    testWidgets(
      'b) registra una nueva cuenta en /register y muestra SnackBar ante correo duplicado',
      (tester) async {
        configureViewport(tester);

        final authRepository = DemoAuthRepository(latency: Duration.zero);
        final walletRepository = InMemoryWalletRepository(
          latency: Duration.zero,
        );
        addTearDown(authRepository.dispose);
        addTearDown(walletRepository.dispose);

        final dependencies = AppDependencies.demo(
          authRepository: authRepository,
          walletRepository: walletRepository,
          weatherRepository: const DemoWeatherRepository(
            latency: Duration.zero,
          ),
        );

        await tester.pumpWidget(WalletApp(dependencies: dependencies));
        await tester.pumpAndSettle();

        expect(find.text('Inicia sesión'), findsOneWidget);

        // Prueba autocompletado de credenciales demo y visibilidad de contraseña.
        await tester.tap(find.text('Completar credenciales demo'));
        await tester.pump();
        final demoEmailField = tester.widget<TextFormField>(
          find.byKey(const ValueKey('auth-email')),
        );
        expect(demoEmailField.controller?.text, DemoAuthRepository.demoEmail);

        await tester.tap(find.byTooltip('Mostrar contraseña'));
        await tester.pump();
        expect(find.byTooltip('Ocultar contraseña'), findsOneWidget);

        // Navega a /register.
        await tester.tap(find.text('¿No tienes cuenta? Regístrate'));
        await tester.pumpAndSettle();

        expect(find.text('Crea tu cuenta'), findsOneWidget);
        expect(find.text('Crear cuenta'), findsOneWidget);
        expect(find.text('Completar credenciales demo'), findsNothing);

        // Valida errores de formulario en /register.
        await tester.tap(find.byKey(const ValueKey('auth-submit')));
        await tester.pump();
        expect(find.text('Ingresa tu correo electrónico.'), findsOneWidget);
        expect(find.text('Ingresa tu contraseña.'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('auth-email')),
          'correo-invalido',
        );
        await tester.enterText(
          find.byKey(const ValueKey('auth-password')),
          '123',
        );
        await tester.tap(find.byKey(const ValueKey('auth-submit')));
        await tester.pump();
        expect(
          find.text('El correo no tiene un formato válido.'),
          findsOneWidget,
        );
        expect(
          find.text('La contraseña debe tener al menos 6 caracteres.'),
          findsOneWidget,
        );

        // Intenta registrar un correo ya existente -> SnackBar de duplicado.
        await tester.enterText(
          find.byKey(const ValueKey('auth-email')),
          DemoAuthRepository.demoEmail,
        );
        await tester.enterText(
          find.byKey(const ValueKey('auth-password')),
          'clave123',
        );
        await tester.tap(find.byKey(const ValueKey('auth-submit')));
        await tester.pumpAndSettle();

        expect(find.text(AuthErrorMessages.emailAlreadyInUse), findsOneWidget);
        expect(find.text('Crea tu cuenta'), findsOneWidget);

        // Registra una nueva cuenta válida -> aterriza en /wallet.
        await tester.enterText(
          find.byKey(const ValueKey('auth-email')),
          'nuevo@unsaac.edu.pe',
        );
        await tester.enterText(
          find.byKey(const ValueKey('auth-password')),
          'clave123',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(find.text('Saldo disponible'), findsOneWidget);
        expect(authRepository.currentUser?.email, 'nuevo@unsaac.edu.pe');
      },
    );

    testWidgets(
      'c) navega entre pestañas de HomeShell (Billetera -> Panel -> Perfil) y cierra sesión hacia /login',
      (tester) async {
        configureViewport(tester);

        final authRepository = DemoAuthRepository(latency: Duration.zero);
        final walletRepository = InMemoryWalletRepository(
          latency: Duration.zero,
        );
        addTearDown(authRepository.dispose);
        addTearDown(walletRepository.dispose);

        final user = await authRepository.signIn(
          email: DemoAuthRepository.demoEmail,
          password: DemoAuthRepository.demoPassword,
        );

        final dependencies = AppDependencies.demo(
          authRepository: authRepository,
          walletRepository: walletRepository,
          weatherRepository: const DemoWeatherRepository(
            latency: Duration.zero,
          ),
        );

        await tester.pumpWidget(WalletApp(dependencies: dependencies));
        await tester.pumpAndSettle();

        // Pestaña 0: Billetera.
        expect(find.text('Saldo disponible'), findsOneWidget);

        // Pestaña 1: Panel financiero + tarjeta de clima.
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Panel'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Panel financiero'), findsOneWidget);
        expect(find.text('Tu dinero, en perspectiva'), findsOneWidget);
        expect(find.byKey(const ValueKey('weather-card')), findsOneWidget);

        // Refresca el clima desde la tarjeta.
        await tester.tap(find.byTooltip('Actualizar clima'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Cusco'), findsOneWidget);

        // Pestaña 2: Perfil -> alterna tema oscuro y cierra sesión.
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Perfil'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(user.email), findsOneWidget);
        expect(find.text('UID: ${user.uid}'), findsOneWidget);

        await tester.tap(find.widgetWithText(SwitchListTile, 'Tema oscuro'));
        await tester.pumpAndSettle();

        final materialApp = tester.widget<MaterialApp>(
          find.byType(MaterialApp),
        );
        expect(materialApp.themeMode, ThemeMode.dark);

        // Cerrar sesión -> GoRouter expulsa automáticamente a /login.
        await tester.tap(find.byKey(const ValueKey('sign-out')));
        await tester.pumpAndSettle();

        expect(find.text('Inicia sesión'), findsOneWidget);
        expect(find.byKey(const ValueKey('auth-submit')), findsOneWidget);
        expect(find.text('Saldo disponible'), findsNothing);
        expect(authRepository.currentUser, isNull);
      },
    );
  });
}

class _FailingSignOutAuthRepository implements AuthRepository {
  _FailingSignOutAuthRepository({required this.initialUser});

  final AppUser initialUser;

  @override
  AppUser? get currentUser => initialUser;

  @override
  Stream<AppUser?> authStateChanges() => Stream<AppUser?>.value(initialUser);

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async => initialUser;

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
  }) async => initialUser;

  @override
  Future<void> signOut() async {
    throw const AuthException('network-request-failed');
  }
}
