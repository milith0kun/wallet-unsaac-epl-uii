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
    on<MovementsStarted>(_onStarted);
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

  /// Inicia la escucha del resumen con `emit.forEach`.
  ///
  /// El handler permanece activo mientras el stream esté vivo, por lo que
  /// puede emitir [MovementsReady] en cada cambio. Los demás eventos se
  /// procesan de forma concurrente (comportamiento por defecto de `Bloc`), de
  /// modo que un alta o una baja no quedan bloqueadas por la escucha.
  ///
  /// TODO(hito1): la versión base captura el error del stream y lo descarta.
  /// Debes emitir `MovementsFailure(loadFailureMessage)` cuando la lectura
  /// falle y comprobar `emit.isDone`. Al fallar, `emit.forEach` cancela la
  /// suscripción; un nuevo `MovementsStarted` puede reintentar la carga.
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
    } on Exception {
      // TODO(hito1): emitir MovementsFailure(loadFailureMessage) si el stream
      // falla. La versión base deja el estado en carga.
    }
  }

  /// TODO(hito1): envolver la operación en try/catch y emitir
  /// `MovementsFailure(addFailureMessage)` si falla. En éxito no se emite un
  /// estado: el stream notifica el nuevo resumen.
  Future<void> _onAdded(
    MovementAdded event,
    Emitter<MovementsState> emit,
  ) async {
    await _repository.addMovement(event.movement);
  }

  /// TODO(hito1): implementar la actualización siguiendo el mismo patrón que
  /// el alta: llamar a `updateMovement`, capturar excepciones y emitir
  /// `MovementsFailure(updateFailureMessage)` si falla. En éxito, el stream
  /// emite el resumen actualizado.
  Future<void> _onUpdated(
    MovementUpdated event,
    Emitter<MovementsState> emit,
  ) async {
    // TODO(hito1): reemplazar este cuerpo vacío.
  }

  /// TODO(hito1): capturar errores y emitir
  /// `MovementsFailure(removeFailureMessage)`.
  Future<void> _onRemoved(
    MovementRemoved event,
    Emitter<MovementsState> emit,
  ) async {
    await _repository.removeMovement(event.movementId);
  }

  /// TODO(hito1): capturar errores y emitir
  /// `MovementsFailure(clearFailureMessage)`.
  Future<void> _onCleared(
    MovementsCleared event,
    Emitter<MovementsState> emit,
  ) async {
    await _repository.clearMovements();
  }
}
