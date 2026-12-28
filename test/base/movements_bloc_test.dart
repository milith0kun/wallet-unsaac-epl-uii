import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/in_memory_wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/wallet_summary.dart';
import 'package:wallet_unsaac/features/wallet/domain/errors/wallet_data_exception.dart';
import 'package:wallet_unsaac/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_bloc.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_event.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_state.dart';

import '../support/test_data.dart';

void main() {
  group('MovementsBloc', () {
    blocTest<MovementsBloc, MovementsState>(
      'emite fallo cuando vaciar el historial lanza una excepción',
      build: () => MovementsBloc(repository: _ClearFailingRepository()),
      seed: () =>
          MovementsReady(WalletSummary(movements: <Movement>[incomeNovember])),
      act: (bloc) => bloc.add(const MovementsCleared()),
      expect: () => [const MovementsFailure(MovementsBloc.clearFailureMessage)],
    );

    group('actualización con cambio de tipo', () {
      late InMemoryWalletRepository repository;

      setUp(() {
        repository = InMemoryWalletRepository(
          latency: Duration.zero,
          movements: <Movement>[incomeNovember, foodNovember],
        );
      });

      tearDown(() => repository.dispose());

      blocTest<MovementsBloc, MovementsState>(
        'conserva el id y recalcula saldo, ingresos y egresos al pasar de egreso a ingreso',
        build: () => MovementsBloc(repository: repository),
        act: (bloc) async {
          bloc.add(const MovementsStarted());
          await Future<void>.delayed(const Duration(milliseconds: 20));
          bloc.add(
            MovementUpdated(
              foodNovember.copyWith(
                title: 'Reembolso de almuerzo',
                type: MovementType.income,
                amount: 120,
              ),
            ),
          );
        },
        wait: const Duration(milliseconds: 100),
        expect: () => [
          const MovementsLoading(),
          isA<MovementsReady>(),
          isA<MovementsReady>(),
        ],
        verify: (bloc) {
          final state = bloc.state as MovementsReady;
          expect(state.summary.movements, hasLength(2));

          final updated = state.summary.movements.firstWhere(
            (movement) => movement.id == foodNovember.id,
          );
          expect(updated.id, foodNovember.id);
          expect(updated.title, 'Reembolso de almuerzo');
          expect(updated.type, MovementType.income);
          expect(updated.amount, 120);

          expect(state.summary.income, 1120);
          expect(state.summary.expenses, 0);
          expect(state.summary.balance, 1120);
        },
      );
    });

    test(
      'cerrar el bloc durante una escritura asíncrona pendiente no emite ni lanza tras close',
      () async {
        final uncaughtErrors = <Object>[];
        await runZonedGuarded(() async {
          final repository = _PendingMutationRepository();
          final bloc = MovementsBloc(repository: repository);
          final emittedStates = <MovementsState>[];
          final subscription = bloc.stream.listen(emittedStates.add);
          addTearDown(subscription.cancel);

          bloc.add(MovementAdded(foodNovember));
          await repository.addStarted.future;

          await bloc.close();
          repository.addCompleter.completeError(
            const WalletDataException('Fallo posterior al cierre'),
          );
          await pumpEventQueue();

          expect(bloc.isClosed, isTrue);
          expect(emittedStates, isEmpty);
        }, (error, _) => uncaughtErrors.add(error));

        expect(uncaughtErrors, isEmpty);
      },
    );

    test(
      'cancela la suscripción activa al fallar un stream vivo antes de close e ignora emisiones tardías',
      () async {
        final repository = _LiveStreamsRepository();
        final bloc = MovementsBloc(repository: repository);
        final emittedStates = <MovementsState>[];
        final subscription = bloc.stream.listen(emittedStates.add);
        addTearDown(() async {
          await subscription.cancel();
          await bloc.close();
          await repository.dispose();
        });

        bloc.add(const MovementsStarted());
        await repository.firstListened.future;

        repository.emitFirstError(
          const WalletDataException('Corte temporal de red'),
        );
        await pumpEventQueue();

        // Verificado explícitamente ANTES de cerrar el bloc.
        expect(bloc.isClosed, isFalse);
        expect(repository.firstSubscriptionCancelled, isTrue);
        expect(repository.firstStreamHasListener, isFalse);
        expect(emittedStates, [
          const MovementsLoading(),
          const MovementsFailure(MovementsBloc.loadFailureMessage),
        ]);

        // Un evento tardío sobre el 1.er stream no debe llegar al bloc.
        repository.emitFirstData(
          WalletSummary(movements: <Movement>[foodNovember]),
        );
        await pumpEventQueue();
        expect(emittedStates, hasLength(2));

        // Reintentar crea una nueva suscripción limpia.
        bloc.add(const MovementsStarted());
        await repository.secondListened.future;
        final recoveredSummary = WalletSummary(
          movements: <Movement>[incomeNovember],
        );
        repository.emitSecondData(recoveredSummary);
        await pumpEventQueue();

        expect(emittedStates, [
          const MovementsLoading(),
          const MovementsFailure(MovementsBloc.loadFailureMessage),
          const MovementsLoading(),
          MovementsReady(recoveredSummary),
        ]);
      },
    );

    test(
      're-disparar MovementsStarted sobre un stream vivo cancela la primera suscripción e ignora emisiones tardías',
      () async {
        final repository = _LiveStreamsRepository();
        final bloc = MovementsBloc(repository: repository);
        final emittedStates = <MovementsState>[];
        final subscription = bloc.stream.listen(emittedStates.add);
        addTearDown(() async {
          await subscription.cancel();
          await bloc.close();
          await repository.dispose();
        });

        bloc.add(const MovementsStarted());
        await repository.firstListened.future;
        final initialSummary = WalletSummary(
          movements: <Movement>[foodNovember],
        );
        repository.emitFirstData(initialSummary);
        await pumpEventQueue();

        expect(repository.firstStreamHasListener, isTrue);
        expect(repository.firstSubscriptionCancelled, isFalse);

        // Simula «Actualizar» / RefreshIndicator estando la escucha activa.
        bloc.add(const MovementsStarted());
        await repository.secondListened.future;
        await pumpEventQueue();

        // Verificado explícitamente ANTES de cerrar el bloc.
        expect(bloc.isClosed, isFalse);
        expect(repository.firstSubscriptionCancelled, isTrue);
        expect(repository.firstStreamHasListener, isFalse);
        expect(repository.secondStreamHasListener, isTrue);

        // Emisión tardía del 1.er stream debe ignorarse; solo cuenta el 2.º.
        repository.emitFirstData(
          WalletSummary(movements: <Movement>[transportNovember]),
        );
        final refreshedSummary = WalletSummary(
          movements: <Movement>[incomeNovember],
        );
        repository.emitSecondData(refreshedSummary);
        await pumpEventQueue();

        expect(emittedStates, [
          const MovementsLoading(),
          MovementsReady(initialSummary),
          const MovementsLoading(),
          MovementsReady(refreshedSummary),
        ]);
      },
    );

    blocTest<MovementsBloc, MovementsState>(
      'emite fallo cuando watchSummary emite un Error no-Exception (TypeError)',
      build: () => MovementsBloc(
        repository: _NonExceptionErrorRepository(
          streamError: _createTypeError(),
        ),
      ),
      act: (bloc) => bloc.add(const MovementsStarted()),
      expect: () => [
        const MovementsLoading(),
        const MovementsFailure(MovementsBloc.loadFailureMessage),
      ],
    );

    blocTest<MovementsBloc, MovementsState>(
      'emite fallo cuando una escritura lanza un Error no-Exception (StateError)',
      build: () => MovementsBloc(
        repository: _NonExceptionErrorRepository(
          writeError: StateError('Documento corrupto en almacenamiento'),
        ),
      ),
      seed: () =>
          MovementsReady(WalletSummary(movements: <Movement>[incomeNovember])),
      act: (bloc) => bloc.add(MovementUpdated(incomeNovember)),
      expect: () => [
        const MovementsFailure(MovementsBloc.updateFailureMessage),
      ],
    );

    group('escrituras silenciosas sin emisión del stream', () {
      late _SilentWriteRepository repository;

      setUp(() {
        repository = _SilentWriteRepository();
      });

      blocTest<MovementsBloc, MovementsState>(
        'no emiten MovementsReady manualmente cuando el stream no notifica',
        build: () => MovementsBloc(repository: repository),
        seed: () => MovementsReady(
          WalletSummary(movements: <Movement>[incomeNovember]),
        ),
        act: (bloc) {
          bloc
            ..add(MovementAdded(foodNovember))
            ..add(MovementUpdated(incomeNovember.copyWith(amount: 1200)))
            ..add(MovementRemoved(incomeNovember.id))
            ..add(const MovementsCleared());
        },
        expect: () => <MovementsState>[],
        verify: (_) {
          expect(repository.addCalls, 1);
          expect(repository.updateCalls, 1);
          expect(repository.removeCalls, 1);
          expect(repository.clearCalls, 1);
        },
      );
    });
  });
}

TypeError _createTypeError() {
  try {
    const Object raw = 'monto-corrupto';
    // ignore: unused_local_variable
    final parsed = raw as double;
  } on TypeError catch (error) {
    return error;
  }
  throw StateError('Se esperaba lanzar TypeError');
}

class _ClearFailingRepository implements WalletRepository {
  @override
  Stream<WalletSummary> watchSummary() => const Stream<WalletSummary>.empty();

  @override
  Future<void> addMovement(Movement movement) async {}

  @override
  Future<void> updateMovement(Movement movement) async {}

  @override
  Future<void> removeMovement(String movementId) async {}

  @override
  Future<void> clearMovements() async {
    throw const WalletDataException('Error al vaciar el historial');
  }
}

class _PendingMutationRepository implements WalletRepository {
  final Completer<void> addStarted = Completer<void>();
  final Completer<void> addCompleter = Completer<void>();

  @override
  Stream<WalletSummary> watchSummary() => const Stream<WalletSummary>.empty();

  @override
  Future<void> addMovement(Movement movement) {
    if (!addStarted.isCompleted) addStarted.complete();
    return addCompleter.future;
  }

  @override
  Future<void> updateMovement(Movement movement) async {}

  @override
  Future<void> removeMovement(String movementId) async {}

  @override
  Future<void> clearMovements() async {}
}

class _LiveStreamsRepository implements WalletRepository {
  final Completer<void> firstListened = Completer<void>();
  final Completer<void> secondListened = Completer<void>();

  late final StreamController<WalletSummary> _firstController =
      StreamController<WalletSummary>.broadcast(
        onListen: () {
          if (!firstListened.isCompleted) firstListened.complete();
        },
        onCancel: () {
          firstSubscriptionCancelled = true;
        },
      );

  late final StreamController<WalletSummary> _secondController =
      StreamController<WalletSummary>.broadcast(
        onListen: () {
          if (!secondListened.isCompleted) secondListened.complete();
        },
      );

  int _watchCalls = 0;
  bool firstSubscriptionCancelled = false;

  bool get firstStreamHasListener => _firstController.hasListener;
  bool get secondStreamHasListener => _secondController.hasListener;

  void emitFirstData(WalletSummary summary) => _firstController.add(summary);

  void emitFirstError(Object error) => _firstController.addError(error);

  void emitSecondData(WalletSummary summary) => _secondController.add(summary);

  Future<void> dispose() async {
    await _firstController.close();
    await _secondController.close();
  }

  @override
  Stream<WalletSummary> watchSummary() {
    _watchCalls += 1;
    return _watchCalls == 1
        ? _firstController.stream
        : _secondController.stream;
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

class _NonExceptionErrorRepository implements WalletRepository {
  _NonExceptionErrorRepository({this.streamError, this.writeError});

  final Object? streamError;
  final Object? writeError;

  @override
  Stream<WalletSummary> watchSummary() {
    final error = streamError;
    if (error != null) return Stream<WalletSummary>.error(error);
    return const Stream<WalletSummary>.empty();
  }

  @override
  Future<void> addMovement(Movement movement) async {
    final error = writeError;
    if (error != null) throw error;
  }

  @override
  Future<void> updateMovement(Movement movement) async {
    final error = writeError;
    if (error != null) throw error;
  }

  @override
  Future<void> removeMovement(String movementId) async {
    final error = writeError;
    if (error != null) throw error;
  }

  @override
  Future<void> clearMovements() async {
    final error = writeError;
    if (error != null) throw error;
  }
}

class _SilentWriteRepository implements WalletRepository {
  int addCalls = 0;
  int updateCalls = 0;
  int removeCalls = 0;
  int clearCalls = 0;

  @override
  Stream<WalletSummary> watchSummary() => const Stream<WalletSummary>.empty();

  @override
  Future<void> addMovement(Movement movement) async {
    addCalls += 1;
  }

  @override
  Future<void> updateMovement(Movement movement) async {
    updateCalls += 1;
  }

  @override
  Future<void> removeMovement(String movementId) async {
    removeCalls += 1;
  }

  @override
  Future<void> clearMovements() async {
    clearCalls += 1;
  }
}
