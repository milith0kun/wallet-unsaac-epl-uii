import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/wallet_summary.dart';
import 'package:wallet_unsaac/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_event.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_state.dart';

/// Bloc que gobierna el resumen de movimientos de Wallet UNSAAC.
///
/// Recibe intenciones ([MovementsEvent]), consulta el repositorio y emite
/// estados ([MovementsState]). No conoce widgets, `BuildContext` ni Firebase:
/// esa separación permite probarlo con `blocTest` en milisegundos.
///
/// El flujo es reactivo: `MovementsStarted` se suscribe a
/// `repository.watchSummary()`; las escrituras (`MovementAdded`,
/// `MovementUpdated`, `MovementRemoved`, `MovementsCleared`) llaman al
/// repositorio y el stream emite el nuevo resumen. El bloc no debe volver a
/// emitir `MovementsReady` por su cuenta después de una escritura.
class MovementsBloc extends Bloc<MovementsEvent, MovementsState> {
  MovementsBloc({required WalletRepository repository})
    : _repository = repository,
      super(const MovementsInitial()) {
    on<MovementsStarted>(_onStarted, transformer: _restartable());
    on<MovementAdded>(_onAdded);
    on<MovementUpdated>(_onUpdated);
    on<MovementRemoved>(_onRemoved);
    on<MovementsCleared>(_onCleared);
  }

  final WalletRepository _repository;

  /// Mensajes estables que la interfaz puede mostrar tal cual. Al vivir en el
  /// bloc, las pruebas verifican el texto sin duplicarlo.
  static const String loadFailureMessage =
      'No se pudieron cargar los movimientos.';
  static const String addFailureMessage = 'No se pudo registrar el movimiento.';
  static const String updateFailureMessage =
      'No se pudo actualizar el movimiento.';
  static const String removeFailureMessage =
      'No se pudo eliminar el movimiento.';
  static const String clearFailureMessage = 'No se pudo vaciar el historial.';

  /// Inicia o reinicia la escucha del resumen con `emit.forEach`.
  ///
  /// El registro con [_restartable] cancela cualquier suscripción previa de
  /// `watchSummary()` al llegar un nuevo [MovementsStarted] (p. ej. al pulsar
  /// «Actualizar» o «Reintentar»). Las escrituras siguen ejecutándose de forma
  /// concurrente para no quedar bloqueadas por la escucha.
  ///
  /// Se omite `onError` en `emit.forEach` para que un error del stream cancele
  /// la suscripción automáticamente y se propague al `catch`, donde se emite
  /// [MovementsFailure] sin dejar suscripciones huérfanas.
  Future<void> _onStarted(
    MovementsStarted event,
    Emitter<MovementsState> emit,
  ) async {
    emit(const MovementsLoading());
    try {
      await emit.forEach<WalletSummary>(
        _repository.watchSummary(),
        onData: MovementsReady.new,
      );
    } on Object {
      if (emit.isDone) return;
      emit(const MovementsFailure(loadFailureMessage));
    }
  }

  Future<void> _onAdded(MovementAdded event, Emitter<MovementsState> emit) =>
      _runMutation(
        () => _repository.addMovement(event.movement),
        emit: emit,
        failureMessage: addFailureMessage,
      );

  Future<void> _onUpdated(
    MovementUpdated event,
    Emitter<MovementsState> emit,
  ) => _runMutation(
    () => _repository.updateMovement(event.movement),
    emit: emit,
    failureMessage: updateFailureMessage,
  );

  Future<void> _onRemoved(
    MovementRemoved event,
    Emitter<MovementsState> emit,
  ) => _runMutation(
    () => _repository.removeMovement(event.movementId),
    emit: emit,
    failureMessage: removeFailureMessage,
  );

  Future<void> _onCleared(
    MovementsCleared event,
    Emitter<MovementsState> emit,
  ) => _runMutation(
    _repository.clearMovements,
    emit: emit,
    failureMessage: clearFailureMessage,
  );

  /// Ejecuta una escritura contra el repositorio y traduce cualquier fallo en
  /// [MovementsFailure]. En éxito no emite estado: el stream de lectura
  /// notifica el resumen actualizado.
  Future<void> _runMutation(
    Future<void> Function() action, {
    required Emitter<MovementsState> emit,
    required String failureMessage,
  }) async {
    try {
      await action();
    } on Object {
      if (emit.isDone) return;
      emit(MovementsFailure(failureMessage));
    }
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
