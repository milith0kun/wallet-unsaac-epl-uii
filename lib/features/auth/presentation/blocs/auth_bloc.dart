import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/auth_error_mapper.dart';
import 'package:wallet_unsaac/features/auth/domain/entities/app_user.dart';
import 'package:wallet_unsaac/features/auth/domain/repositories/auth_repository.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_event.dart';
import 'package:wallet_unsaac/features/auth/presentation/blocs/auth_state.dart';

/// Bloc que gobierna la sesión del usuario.
///
/// Responsabilidades:
/// - restaurar la sesión al arrancar (`AuthStarted`);
/// - iniciar sesión, registrarse y cerrar sesión;
/// - traducir errores del repositorio a mensajes de [AuthErrorMapper];
/// - mantener la sesión sincronizada con `authStateChanges`.
///
/// No conoce `BuildContext`, widgets ni GoRouter. El guardián de rutas lee su
/// estado y reacciona a sus emisiones.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required AuthRepository repository})
    : _repository = repository,
      super(const AuthInitial()) {
    on<AuthStarted>(_onStarted, transformer: _restartable());
    on<AuthSignInRequested>(_onSignIn);
    on<AuthSignUpRequested>(_onSignUp);
    on<AuthSignOutRequested>(_onSignOut);
  }

  final AuthRepository _repository;

  /// Restaura la sesión y se suscribe a los cambios del proveedor con
  /// `emit.forEach`.
  ///
  /// El registro con [_restartable] cancela cualquier suscripción previa de
  /// `authStateChanges()` al llegar un nuevo [AuthStarted]. Se omite `onError`
  /// en `emit.forEach` para que un fallo del stream cancele la suscripción con
  /// `cancelOnError: true` y se propague al `catch`, donde se emite
  /// [AuthFailure] sin dejar suscripciones huérfanas.
  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    try {
      await emit.forEach<AppUser?>(
        _repository.authStateChanges(),
        onData: _stateForUser,
      );
    } on Object catch (error) {
      if (emit.isDone) return;
      emit(AuthFailure(AuthErrorMapper.messageFor(error)));
    }
  }

  Future<void> _onSignIn(
    AuthSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final user = await _repository.signIn(
        email: event.email,
        password: event.password,
      );
      _emitUser(user, emit);
    } on Object catch (error) {
      if (emit.isDone) return;
      emit(AuthFailure(AuthErrorMapper.messageFor(error)));
    }
  }

  Future<void> _onSignUp(
    AuthSignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final user = await _repository.signUp(
        email: event.email,
        password: event.password,
      );
      _emitUser(user, emit);
    } on Object catch (error) {
      if (emit.isDone) return;
      emit(AuthFailure(AuthErrorMapper.messageFor(error)));
    }
  }

  Future<void> _onSignOut(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await _repository.signOut();
      _emitUser(null, emit);
    } on Object catch (error) {
      if (emit.isDone) return;
      emit(AuthFailure(AuthErrorMapper.messageFor(error)));
    }
  }

  static AuthState _stateForUser(AppUser? user) =>
      user == null ? const AuthUnauthenticated() : AuthAuthenticated(user);

  /// Emite el estado de sesión solo si cambió. Evita estados duplicados cuando
  /// el repositorio también notifica el cambio por `authStateChanges`.
  void _emitUser(AppUser? user, Emitter<AuthState> emit) {
    if (emit.isDone) return;
    final next = _stateForUser(user);
    if (state != next) emit(next);
  }
}

/// Transformador `switchMap` puro en Dart: al llegar un nuevo evento cancela el
/// stream (y con ello el `Emitter` y la suscripción `emit.forEach`) del evento
/// anterior antes de iniciar el nuevo.
EventTransformer<E> _restartable<E>() {
  return (events, mapper) {
    final controller = StreamController<E>(sync: true);

    controller.onListen = () {
      StreamSubscription<E>? innerSubscription;
      var isOuterDone = false;

      final outerSubscription = events.listen(
        (event) {
          final previous = innerSubscription;
          innerSubscription = null;
          if (previous != null) {
            unawaited(previous.cancel());
          }

          var innerDone = false;
          late final StreamSubscription<E> next;
          next = mapper(event).listen(
            controller.add,
            onError: controller.addError,
            onDone: () {
              innerDone = true;
              if (identical(innerSubscription, next)) {
                innerSubscription = null;
                if (isOuterDone && !controller.isClosed) {
                  controller.close();
                }
              }
            },
          );
          if (!innerDone) {
            innerSubscription = next;
          } else if (isOuterDone && !controller.isClosed) {
            controller.close();
          }
        },
        onError: controller.addError,
        onDone: () {
          isOuterDone = true;
          if (innerSubscription == null && !controller.isClosed) {
            controller.close();
          }
        },
      );

      controller.onCancel = () {
        final activeInner = innerSubscription;
        innerSubscription = null;
        final cancels = <Future<void>>[
          outerSubscription.cancel(),
          if (activeInner != null) activeInner.cancel(),
        ];
        return Future.wait<void>(cancels).then((_) {});
      };
    };

    return controller.stream;
  };
}
