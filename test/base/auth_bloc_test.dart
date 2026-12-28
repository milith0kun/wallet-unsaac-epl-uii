import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_bloc.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_event.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_state.dart';

void main() {
  group('AuthBloc', () {
    late DemoAuthRepository repository;

    setUp(() {
      repository = DemoAuthRepository(latency: Duration.zero);
    });

    tearDown(() => repository.dispose());

    blocTest<AuthBloc, AuthState>(
      'emite carga y sesión autenticada al iniciar sesión',
      build: () => AuthBloc(repository: repository),
      act: (bloc) => bloc.add(
        const AuthSignInRequested(
          email: DemoAuthRepository.demoEmail,
          password: DemoAuthRepository.demoPassword,
        ),
      ),
      expect: () => [const AuthLoading(), isA<AuthAuthenticated>()],
    );

    blocTest<AuthBloc, AuthState>(
      'emite carga y fallo cuando las credenciales son inválidas',
      build: () => AuthBloc(repository: repository),
      act: (bloc) => bloc.add(
        const AuthSignInRequested(
          email: DemoAuthRepository.demoEmail,
          password: 'incorrecta',
        ),
      ),
      expect: () => [const AuthLoading(), isA<AuthFailure>()],
    );

    blocTest<AuthBloc, AuthState>(
      'emite carga y sesión no autenticada al cerrar sesión',
      setUp: () async {
        await repository.signIn(
          email: DemoAuthRepository.demoEmail,
          password: DemoAuthRepository.demoPassword,
        );
      },
      build: () => AuthBloc(repository: repository),
      act: (bloc) => bloc.add(const AuthSignOutRequested()),
      expect: () => [const AuthLoading(), const AuthUnauthenticated()],
    );
  });
}
