import 'package:equatable/equatable.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';

/// Intenciones que la interfaz envía al [MovementsBloc].
sealed class MovementsEvent extends Equatable {
  const MovementsEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Inicia o reinicia la escucha del resumen de movimientos.
final class MovementsStarted extends MovementsEvent {
  const MovementsStarted();
}

/// Solicita registrar un movimiento nuevo.
final class MovementAdded extends MovementsEvent {
  const MovementAdded(this.movement);

  final Movement movement;

  @override
  List<Object?> get props => [movement];
}

/// Solicita actualizar un movimiento existente.
final class MovementUpdated extends MovementsEvent {
  const MovementUpdated(this.movement);

  final Movement movement;

  @override
  List<Object?> get props => [movement];
}

/// Solicita eliminar un movimiento por su identificador.
final class MovementRemoved extends MovementsEvent {
  const MovementRemoved(this.movementId);

  final String movementId;

  @override
  List<Object?> get props => [movementId];
}

/// Solicita vaciar todo el historial del usuario.
final class MovementsCleared extends MovementsEvent {
  const MovementsCleared();
}
