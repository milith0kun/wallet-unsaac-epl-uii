import 'package:bloc_test/bloc_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/core/router/app_routes.dart';
import 'package:wallet_unsaac/core/router/auth_redirect.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/auth_error_mapper.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:wallet_unsaac/features/auth/domain/entities/app_user.dart';
import 'package:wallet_unsaac/features/auth/domain/errors/auth_exception.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_bloc.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_event.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_state.dart';

/// Pruebas de aceptación del Hito 2 — Autenticación, sesión y rutas.
void main() {
  const user = AppUser(uid: 'uid-1', email: 'demo@unsaac.edu.pe');

  group('H2 · authRedirect', () {
    test('sin sesión, una ruta privada redirige al login', () {
      expect(
        authRedirect(
          state: const AuthUnauthenticated(),
          location: AppRoutes.wallet,
        ),
        AppRoutes.login,
      );
    });

    test('mientras se restaura la sesión no se muestra el área privada', () {
      expect(
        authRedirect(
          state: const AuthLoading(),
          location: AppRoutes.dashboard,
        ),
        AppRoutes.login,
      );
      expect(
        authRedirect(
          state: const AuthInitial(),
          location: AppRoutes.profile,
        ),
        AppRoutes.login,
      );
    });

    test('un fallo de autenticación tampoco da acceso al área privada', () {
      expect(
        authRedirect(
          state: const AuthFailure('Credenciales inválidas'),
          location: AppRoutes.movementNew,
        ),
        AppRoutes.login,
      );
    });

    test('con sesión, las rutas privadas se permiten', () {
      expect(
        authRedirect(
          state: const AuthAuthenticated(user),
          location: AppRoutes.wallet,
        ),
        isNull,
      );
      expect(
        authRedirect(
          state: const AuthAuthenticated(user),
          location: '/movement/tx-1',
        ),
        isNull,
      );
    });

    test('con sesión, login y registro redirigen a la billetera', () {
      expect(
        authRedirect(
          state: const AuthAuthenticated(user),
          location: AppRoutes.login,
        ),
        AppRoutes.wallet,
      );
      expect(
        authRedirect(
          state: const AuthAuthenticated(user),
          location: AppRoutes.register,
        ),
        AppRoutes.wallet,
      );
    });

    test('las rutas públicas se permiten sin sesión', () {
      expect(
        authRedirect(
          state: const AuthUnauthenticated(),
          location: AppRoutes.login,
        ),
        isNull,
      );
      expect(
        authRedirect(
          state: const AuthUnauthenticated(),
          location: AppRoutes.register,
        ),
        isNull,
      );
    });
  });

  group('H2 · AuthErrorMapper', () {
    test('traduce los códigos principales de Firebase Auth', () {
      expect(
        AuthErrorMapper.messageFor(
          FirebaseAuthException(code: 'invalid-email', message: ''),
        ),
        AuthErrorMessages.invalidEmail,
      );
      expect(
        AuthErrorMapper.messageFor(
          FirebaseAuthException(code: 'user-not-found', message: ''),
        ),
        AuthErrorMessages.invalidCredentials,
      );
      expect(
        AuthErrorMapper.messageFor(
          FirebaseAuthException(code: 'wrong-password', message: ''),
        ),
        AuthErrorMessages.invalidCredentials,
      );
      expect(
        AuthErrorMapper.messageFor(
          FirebaseAuthException(code: 'invalid-credential', message: ''),
        ),
        AuthErrorMessages.invalidCredentials,
      );
      expect(
        AuthErrorMapper.messageFor(
          FirebaseAuthException(code: 'email-already-in-use', message: ''),
        ),
        AuthErrorMessages.emailAlreadyInUse,
      );
      expect(
        AuthErrorMapper.messageFor(
          FirebaseAuthException(code: 'weak-password', message: ''),
        ),
        AuthErrorMessages.weakPassword,
      );
      expect(
        AuthErrorMapper.messageFor(
          FirebaseAuthException(code: 'too-many-requests', message: ''),
        ),
        AuthErrorMessages.tooManyRequests,
      );
      expect(
        AuthErrorMapper.messageFor(
          FirebaseAuthException(code: 'network-request-failed', message: ''),
        ),
        AuthErrorMessages.network,
      );
      expect(
        AuthErrorMapper.messageFor(
          FirebaseAuthException(code: 'user-disabled', message: ''),
        ),
        AuthErrorMessages.userDisabled,
      );
    });

    test('traduce también los códigos del repositorio demo', () {
      expect(
        AuthErrorMapper.messageFor(const AuthException('wrong-password')),
        AuthErrorMessages.invalidCredentials,
      );
      expect(
        AuthErrorMapper.messageFor(const AuthException('email-already-in-use')),
        AuthErrorMessages.emailAlreadyInUse,
      );
    });

    test('un error desconocido usa el mensaje genérico', () {
      expect(
        AuthErrorMapper.messageFor(Exception('inesperado')),
        AuthErrorMessages.unknown,
      );
      expect(
        AuthErrorMapper.messageFor(const AuthException('codigo-raro')),
        AuthErrorMessages.unknown,
      );
    });
  });

  group('H2 · AuthBloc', () {
    late DemoAuthRepository repository;

    setUp(() {
      repository = DemoAuthRepository(latency: Duration.zero);
    });

    tearDown(() => repository.dispose());

    blocTest<AuthBloc, AuthState>(
      'restaura la sesión vigente al arrancar',
      setUp: () async {
        await repository.signIn(
          email: DemoAuthRepository.demoEmail,
          password: DemoAuthRepository.demoPassword,
        );
      },
      build: () => AuthBloc(repository: repository),
      act: (bloc) => bloc.add(const AuthStarted()),
      expect: () => [
        const AuthLoading(),
        AuthAuthenticated(repository.currentUser!),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'emite sesión no autenticada cuando no hay usuario',
      build: () => AuthBloc(repository: repository),
      act: (bloc) => bloc.add(const AuthStarted()),
      expect: () => [const AuthLoading(), const AuthUnauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'refleja el cierre de sesión en el estado',
      setUp: () async {
        await repository.signIn(
          email: DemoAuthRepository.demoEmail,
          password: DemoAuthRepository.demoPassword,
        );
      },
      build: () => AuthBloc(repository: repository),
      act: (bloc) => bloc.add(const AuthSignOutRequested()),
      expect: () => [
        const AuthLoading(),
        const AuthUnauthenticated(),
      ],
    );
  });
}
