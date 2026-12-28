import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/core/router/app_routes.dart';
import 'package:wallet_unsaac/core/router/auth_redirect.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/auth_error_mapper.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:wallet_unsaac/features/auth/domain/entities/app_user.dart';
import 'package:wallet_unsaac/features/auth/domain/errors/auth_exception.dart';
import 'package:wallet_unsaac/features/auth/domain/repositories/auth_repository.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_bloc.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_event.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_state.dart';

void main() {
  const firstUser = AppUser(uid: 'uid-1', email: 'uno@unsaac.edu.pe');
  const secondUser = AppUser(uid: 'uid-2', email: 'dos@unsaac.edu.pe');
  const staleUser = AppUser(uid: 'uid-stale', email: 'viejo@unsaac.edu.pe');

  group('H2 · AuthBloc (pruebas propias)', () {
    test(
      'fallo del stream authStateChanges emite AuthLoading y AuthFailure(network) '
      'y cancela la suscripción antes de close()',
      () async {
        final repository = _LiveAuthStreamsRepository();
        final bloc = AuthBloc(repository: repository);
        final emittedStates = <AuthState>[];
        final subscription = bloc.stream.listen(emittedStates.add);
        addTearDown(() async {
          await subscription.cancel();
          await bloc.close();
          await repository.dispose();
        });

        bloc.add(const AuthStarted());
        await repository.firstListened.future;

        repository.emitFirstError(
          const AuthException('network-request-failed'),
        );
        await pumpEventQueue();

        // Verificado explícitamente ANTES de cerrar el bloc.
        expect(bloc.isClosed, isFalse);
        expect(repository.firstSubscriptionCancelled, isTrue);
        expect(repository.firstStreamHasListener, isFalse);
        expect(emittedStates, [
          const AuthLoading(),
          const AuthFailure(AuthErrorMessages.network),
        ]);

        // Emisiones tardías del 1.er stream no deben llegar al bloc.
        repository.emitFirstData(staleUser);
        await pumpEventQueue();
        expect(emittedStates, hasLength(2));
      },
    );

    test('re-disparo de AuthStarted sobre stream vivo cancela la suscripción '
        'anterior antes de close() e ignora emisiones tardías', () async {
      final repository = _LiveAuthStreamsRepository();
      final bloc = AuthBloc(repository: repository);
      final emittedStates = <AuthState>[];
      final subscription = bloc.stream.listen(emittedStates.add);
      addTearDown(() async {
        await subscription.cancel();
        await bloc.close();
        await repository.dispose();
      });

      bloc.add(const AuthStarted());
      await repository.firstListened.future;
      repository.emitFirstData(firstUser);
      await pumpEventQueue();

      expect(repository.firstStreamHasListener, isTrue);
      expect(repository.firstSubscriptionCancelled, isFalse);

      // Re-disparo mientras el 1.er stream sigue activo.
      bloc.add(const AuthStarted());
      await repository.secondListened.future;
      await pumpEventQueue();

      // Verificado explícitamente ANTES de cerrar el bloc.
      expect(bloc.isClosed, isFalse);
      expect(repository.firstSubscriptionCancelled, isTrue);
      expect(repository.firstStreamHasListener, isFalse);
      expect(repository.secondStreamHasListener, isTrue);

      // Un evento tardío del 1.er stream se ignora; solo cuenta el 2.º.
      repository.emitFirstData(staleUser);
      repository.emitSecondData(secondUser);
      await pumpEventQueue();

      expect(emittedStates, [
        const AuthLoading(),
        const AuthAuthenticated(firstUser),
        const AuthLoading(),
        const AuthAuthenticated(secondUser),
      ]);
    });

    test('AuthStarted activo + AuthSignOutRequested transita limpiamente sin '
        'estados duplicados', () async {
      final repository = DemoAuthRepository(latency: Duration.zero);
      final signedInUser = await repository.signIn(
        email: DemoAuthRepository.demoEmail,
        password: DemoAuthRepository.demoPassword,
      );
      final bloc = AuthBloc(repository: repository);
      final emittedStates = <AuthState>[];
      final subscription = bloc.stream.listen(emittedStates.add);
      addTearDown(() async {
        await subscription.cancel();
        await bloc.close();
        await repository.dispose();
      });

      bloc.add(const AuthStarted());
      await pumpEventQueue();

      bloc.add(const AuthSignOutRequested());
      await pumpEventQueue();

      expect(emittedStates, [
        const AuthLoading(),
        AuthAuthenticated(signedInUser),
        const AuthLoading(),
        const AuthUnauthenticated(),
      ]);
    });

    blocTest<AuthBloc, AuthState>(
      'captura un Error no-Exception (StateError) en signIn y emite fallo genérico',
      build: () => AuthBloc(
        repository: _ThrowingAuthRepository(
          StateError('Firebase no devolvió un usuario autenticado.'),
        ),
      ),
      act: (bloc) => bloc.add(
        const AuthSignInRequested(
          email: DemoAuthRepository.demoEmail,
          password: DemoAuthRepository.demoPassword,
        ),
      ),
      expect: () => [
        const AuthLoading(),
        const AuthFailure(AuthErrorMessages.unknown),
      ],
    );

    test(
      'cerrar el bloc durante un signIn pendiente no emite ni lanza tras close()',
      () async {
        final uncaughtErrors = <Object>[];
        await runZonedGuarded(() async {
          final repository = _PendingSignInRepository();
          final bloc = AuthBloc(repository: repository);
          final emittedStates = <AuthState>[];
          final subscription = bloc.stream.listen(emittedStates.add);
          addTearDown(subscription.cancel);

          bloc.add(
            const AuthSignInRequested(
              email: DemoAuthRepository.demoEmail,
              password: DemoAuthRepository.demoPassword,
            ),
          );
          await repository.signInStarted.future;

          await bloc.close();
          repository.signInCompleter.completeError(
            const AuthException('network-request-failed'),
          );
          await pumpEventQueue();

          expect(bloc.isClosed, isTrue);
          expect(emittedStates, [const AuthLoading()]);
        }, (error, _) => uncaughtErrors.add(error));

        expect(uncaughtErrors, isEmpty);
      },
    );
  });

  group('H2 · authRedirect (matriz de rutas protegidas y registro)', () {
    test(
      'protege /movement/:id y /dashboard bajo AuthInitial, AuthLoading, '
      'AuthFailure y AuthUnauthenticated, y permite /register sin sesión',
      () {
        const nonAuthenticatedStates = <AuthState>[
          AuthInitial(),
          AuthLoading(),
          AuthFailure(AuthErrorMessages.network),
          AuthUnauthenticated(),
        ];

        for (final state in nonAuthenticatedStates) {
          expect(
            authRedirect(state: state, location: AppRoutes.movement('mov-42')),
            AppRoutes.login,
            reason: '/movement/:id debe redirigir a /login en $state',
          );
          expect(
            authRedirect(state: state, location: AppRoutes.dashboard),
            AppRoutes.login,
            reason: '/dashboard debe redirigir a /login en $state',
          );
          expect(
            authRedirect(state: state, location: AppRoutes.register),
            isNull,
            reason: '/register debe permitirse sin sesión en $state',
          );
        }
      },
    );
  });
}

class _LiveAuthStreamsRepository implements AuthRepository {
  final Completer<void> firstListened = Completer<void>();
  final Completer<void> secondListened = Completer<void>();

  late final StreamController<AppUser?> _firstController =
      StreamController<AppUser?>.broadcast(
        onListen: () {
          if (!firstListened.isCompleted) firstListened.complete();
        },
        onCancel: () {
          firstSubscriptionCancelled = true;
        },
      );

  late final StreamController<AppUser?> _secondController =
      StreamController<AppUser?>.broadcast(
        onListen: () {
          if (!secondListened.isCompleted) secondListened.complete();
        },
      );

  int _watchCalls = 0;
  bool firstSubscriptionCancelled = false;

  bool get firstStreamHasListener => _firstController.hasListener;
  bool get secondStreamHasListener => _secondController.hasListener;

  void emitFirstData(AppUser? user) => _firstController.add(user);

  void emitFirstError(Object error) => _firstController.addError(error);

  void emitSecondData(AppUser? user) => _secondController.add(user);

  Future<void> dispose() async {
    await _firstController.close();
    await _secondController.close();
  }

  @override
  AppUser? get currentUser => null;

  @override
  Stream<AppUser?> authStateChanges() {
    _watchCalls += 1;
    return _watchCalls == 1
        ? _firstController.stream
        : _secondController.stream;
  }

  @override
  Future<AppUser> signIn({required String email, required String password}) =>
      Future<AppUser>.error(UnimplementedError());

  @override
  Future<AppUser> signUp({required String email, required String password}) =>
      Future<AppUser>.error(UnimplementedError());

  @override
  Future<void> signOut() async {}
}

class _ThrowingAuthRepository implements AuthRepository {
  const _ThrowingAuthRepository(this.error);

  final Object error;

  @override
  AppUser? get currentUser => null;

  @override
  Stream<AppUser?> authStateChanges() => const Stream<AppUser?>.empty();

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async => throw error;

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
  }) async => throw error;

  @override
  Future<void> signOut() async => throw error;
}

class _PendingSignInRepository implements AuthRepository {
  final Completer<void> signInStarted = Completer<void>();
  final Completer<AppUser> signInCompleter = Completer<AppUser>();

  @override
  AppUser? get currentUser => null;

  @override
  Stream<AppUser?> authStateChanges() => const Stream<AppUser?>.empty();

  @override
  Future<AppUser> signIn({required String email, required String password}) {
    if (!signInStarted.isCompleted) signInStarted.complete();
    return signInCompleter.future;
  }

  @override
  Future<AppUser> signUp({required String email, required String password}) =>
      Future<AppUser>.error(UnimplementedError());

  @override
  Future<void> signOut() async {}
}
