import 'dart:async';

import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/wallet_summary.dart';
import 'package:wallet_unsaac/features/wallet/domain/errors/wallet_data_exception.dart';
import 'package:wallet_unsaac/features/wallet/domain/repositories/wallet_repository.dart';

/// Implementación de demostración con datos en memoria.
///
/// Simula latencia de red para que la interfaz muestre un estado de carga real
/// y mantiene un `StreamController` para que el bloc se comporte como lo hará
/// con Firestore: las escrituras no devuelven el resumen, el stream notifica el
/// cambio. Los datos se reinician al cerrar la aplicación.
class InMemoryWalletRepository implements WalletRepository {
  InMemoryWalletRepository({
    this.latency = const Duration(milliseconds: 250),
    List<Movement>? movements,
    bool seedDemo = true,
  }) : _movements = List<Movement>.of(
         movements ?? (seedDemo ? _demoMovements : const <Movement>[]),
       ) {
    _sortNewestFirst();
  }

  final Duration latency;

  /// Lista propia y mutable. Se copia la semilla para no modificar la lista
  /// de demostración ni la que recibe una prueba.
  final List<Movement> _movements;
  final StreamController<WalletSummary> _updates =
      StreamController<WalletSummary>.broadcast();

  int _sequence = 0;

  @override
  Stream<WalletSummary> watchSummary() {
    // Cada suscriptor recibe primero el estado vigente y luego las escrituras.
    // Se usa Stream.multi para que el primer evento quede encolado en el mismo
    // instante en que se escucha; un `async*` lo emitiría en un microtask y
    // podría perder una escritura inmediata.
    return Stream<WalletSummary>.multi((controller) {
      controller.add(_snapshot());
      final subscription = _updates.stream.listen(
        controller.add,
        onError: controller.addError,
      );
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> addMovement(Movement movement) async {
    await _simulateNetwork();
    final id = movement.id.isEmpty ? _generateId() : movement.id;
    if (_movements.any((existing) => existing.id == id)) {
      throw WalletDataException('Ya existe un movimiento con id $id.');
    }
    _movements.add(movement.copyWith(id: id));
    _sortNewestFirst();
    _emitSnapshot();
  }

  @override
  Future<void> updateMovement(Movement movement) async {
    await _simulateNetwork();
    final index = _movements.indexWhere((item) => item.id == movement.id);
    if (index == -1) {
      throw const WalletDataException(
        'El movimiento que intentas actualizar no existe.',
      );
    }
    _movements[index] = movement;
    _sortNewestFirst();
    _emitSnapshot();
  }

  @override
  Future<void> removeMovement(String movementId) async {
    await _simulateNetwork();
    _movements.removeWhere((movement) => movement.id == movementId);
    _sortNewestFirst();
    _emitSnapshot();
  }

  @override
  Future<void> clearMovements() async {
    await _simulateNetwork();
    _movements.clear();
    _emitSnapshot();
  }

  Future<void> _simulateNetwork() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
  }

  /// Entrega una vista inmutable: el bloc y la interfaz no pueden alterar la
  /// lista interna del repositorio.
  WalletSummary _snapshot() =>
      WalletSummary(movements: List<Movement>.unmodifiable(_movements));

  void _emitSnapshot() {
    if (!_updates.isClosed) _updates.add(_snapshot());
  }

  void _sortNewestFirst() {
    _movements.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
  }

  String _generateId() {
    _sequence += 1;
    return 'tx-${DateTime.now().microsecondsSinceEpoch}-$_sequence';
  }

  /// Cierra el stream de actualizaciones. El repositorio no se usa después.
  Future<void> dispose() => _updates.close();

  static final List<Movement> _demoMovements = <Movement>[
    Movement(
      id: 'tx-001',
      title: 'Sueldo de octubre',
      category: 'Trabajo',
      amount: 1100,
      type: MovementType.income,
      date: DateTime(2026, 10, 1),
    ),
    Movement(
      id: 'tx-002',
      title: 'Alquiler de habitación',
      category: 'Vivienda',
      amount: 320,
      type: MovementType.expense,
      date: DateTime(2026, 10, 3),
    ),
    Movement(
      id: 'tx-003',
      title: 'Compras semanales',
      category: 'Alimentación',
      amount: 180,
      type: MovementType.expense,
      date: DateTime(2026, 10, 12),
    ),
    Movement(
      id: 'tx-004',
      title: 'Sueldo de prácticas',
      category: 'Trabajo',
      amount: 1200,
      type: MovementType.income,
      date: DateTime(2026, 11, 2),
    ),
    Movement(
      id: 'tx-005',
      title: 'Beca de comedor',
      category: 'Beca',
      amount: 450,
      type: MovementType.income,
      date: DateTime(2026, 11, 3),
    ),
    Movement(
      id: 'tx-006',
      title: 'Pensión universitaria',
      category: 'Educación',
      amount: 350,
      type: MovementType.expense,
      date: DateTime(2026, 11, 4),
    ),
    Movement(
      id: 'tx-007',
      title: 'Pasajes al campus',
      category: 'Transporte',
      amount: 48,
      type: MovementType.expense,
      date: DateTime(2026, 11, 6),
    ),
    Movement(
      id: 'tx-008',
      title: 'Almuerzo en el comedor',
      category: 'Alimentación',
      amount: 7.50,
      type: MovementType.expense,
      date: DateTime(2026, 11, 6),
    ),
    Movement(
      id: 'tx-009',
      title: 'Plan de internet',
      category: 'Servicios',
      amount: 89.90,
      type: MovementType.expense,
      date: DateTime(2026, 11, 7),
    ),
    Movement(
      id: 'tx-010',
      title: 'Venta de apuntes',
      category: 'Ingreso extra',
      amount: 120,
      type: MovementType.income,
      date: DateTime(2026, 11, 9),
    ),
  ];
}
