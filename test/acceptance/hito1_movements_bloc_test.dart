import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/in_memory_wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/wallet_summary.dart';
import 'package:wallet_unsaac/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_bloc.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_event.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_state.dart';

import '../support/test_data.dart';

/// Pruebas de aceptación del Hito 1 — Arquitectura, BLoC y errores.
///
/// En el estado inicial del repositorio estas pruebas fallan: son la
/// especificación ejecutable de lo que debes implementar. Cuando termines el
/// hito, `flutter test test/acceptance/hito1_movements_bloc_test.dart` debe
/// quedar en verde.
void main() {
  group('H1 · MovementsBloc', () {
    blocTest<MovementsBloc, MovementsState>(
      'actualiza un movimiento y el stream emite el resumen actualizado',
      build: () => MovementsBloc(
        repository: InMemoryWalletRepository(
          latency: Duration.zero,
          movements: <Movement>[
            incomeNovember,
            foodNovember,
            transportNovember,
          ],
        ),
      ),
      act: (bloc) async {
        bloc.add(const MovementsStarted());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(
          MovementUpdated(
            foodNovember.copyWith(
              title: 'Almuerzo actualizado',
              amount: 150,
            ),
          ),
        );
      },
      wait: const Duration(milliseconds: 100),
      expect: () => [
        isA<MovementsLoading>(),
        isA<MovementsReady>(),
        isA<MovementsReady>(),
      ],
      verify: (bloc) {
        final state = bloc.state as MovementsReady;
        final updated = state.summary.movements.firstWhere(
          (movement) => movement.id == foodNovember.id,
        );
        expect(updated.title, 'Almuerzo actualizado');
        expect(updated.amount, 150);
        expect(state.summary.expenses, 200);
      },
    );

    blocTest<MovementsBloc, MovementsState>(
      'emite fallo si se intenta actualizar un movimiento inexistente',
      build: () => MovementsBloc(
        repository: InMemoryWalletRepository(
          latency: Duration.zero,
          movements: <Movement>[incomeNovember],
        ),
      ),
      seed: () => MovementsReady(
        WalletSummary(movements: <Movement>[incomeNovember]),
      ),
      act: (bloc) => bloc.add(
        MovementUpdated(foodNovember.copyWith(id: 'tx-inexistente')),
      ),
      expect: () => [
        const MovementsFailure(MovementsBloc.updateFailureMessage),
      ],
    );

    blocTest<MovementsBloc, MovementsState>(
      'emite fallo cuando el alta lanza una excepción',
      build: () => MovementsBloc(repository: _FailingRepository()),
      seed: () => MovementsReady(
        WalletSummary(movements: <Movement>[incomeNovember]),
      ),
      act: (bloc) => bloc.add(MovementAdded(foodNovember)),
      expect: () => [const MovementsFailure(MovementsBloc.addFailureMessage)],
    );

    blocTest<MovementsBloc, MovementsState>(
      'emite fallo cuando la eliminación lanza una excepción',
      build: () => MovementsBloc(repository: _FailingRepository()),
      seed: () => MovementsReady(
        WalletSummary(movements: <Movement>[incomeNovember]),
      ),
      act: (bloc) => bloc.add(const MovementRemoved('tx-a')),
      expect: () => [
        const MovementsFailure(MovementsBloc.removeFailureMessage),
      ],
    );

    blocTest<MovementsBloc, MovementsState>(
      'emite fallo cuando el stream de lectura falla',
      build: () => MovementsBloc(repository: _FailingRepository()),
      act: (bloc) => bloc.add(const MovementsStarted()),
      expect: () => [
        const MovementsLoading(),
        const MovementsFailure(MovementsBloc.loadFailureMessage),
      ],
    );

    blocTest<MovementsBloc, MovementsState>(
      'permite reintentar la carga después de un fallo del stream',
      build: () => MovementsBloc(repository: _ErrorThenSuccessRepository()),
      act: (bloc) async {
        bloc.add(const MovementsStarted());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const MovementsStarted());
      },
      wait: const Duration(milliseconds: 100),
      expect: () => [
        const MovementsLoading(),
        const MovementsFailure(MovementsBloc.loadFailureMessage),
        const MovementsLoading(),
        MovementsReady(
          WalletSummary(movements: <Movement>[incomeNovember]),
        ),
      ],
    );
  });
}

/// Repositorio que falla en todas las operaciones.
class _FailingRepository implements WalletRepository {
  @override
  Stream<WalletSummary> watchSummary() =>
      Stream<WalletSummary>.error(Exception('Sin conexión'));

  @override
  Future<void> addMovement(Movement movement) async {
    throw Exception('Sin conexión');
  }

  @override
  Future<void> updateMovement(Movement movement) async {
    throw Exception('Sin conexión');
  }

  @override
  Future<void> removeMovement(String movementId) async {
    throw Exception('Sin conexión');
  }

  @override
  Future<void> clearMovements() async {
    throw Exception('Sin conexión');
  }
}

/// Primer intento falla; el segundo entrega un resumen válido.
class _ErrorThenSuccessRepository implements WalletRepository {
  int _calls = 0;

  @override
  Stream<WalletSummary> watchSummary() {
    _calls += 1;
    if (_calls == 1) {
      return Stream<WalletSummary>.error(Exception('Sin conexión'));
    }
    return Stream<WalletSummary>.value(
      WalletSummary(movements: <Movement>[incomeNovember]),
    );
  }

  @override
  Future<void> addMovement(Movement movement) async {}

  @override
  Future<void> updateMovement(Movement movement) async {}

  @override
  Future<void> removeMovement(String movementId) async {}

  @override
  Future<void> clearMovements() async {}
}
