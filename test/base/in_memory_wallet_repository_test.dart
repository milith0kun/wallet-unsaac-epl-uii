import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/in_memory_wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/domain/errors/wallet_data_exception.dart';

void main() {
  group('InMemoryWalletRepository', () {
    late InMemoryWalletRepository repository;

    setUp(() {
      repository = InMemoryWalletRepository(
        latency: Duration.zero,
        movements: <Movement>[
          Movement(
            id: 'tx-1',
            title: 'Sueldo',
            category: 'Trabajo',
            amount: 1000,
            type: MovementType.income,
            date: DateTime(2026, 11, 2),
          ),
          Movement(
            id: 'tx-2',
            title: 'Pasajes',
            category: 'Transporte',
            amount: 50,
            type: MovementType.expense,
            date: DateTime(2026, 11, 3),
          ),
        ],
      );
    });

    tearDown(() => repository.dispose());

    test('emite el resumen vigente al suscribirse', () async {
      final summary = await repository.watchSummary().first;

      expect(summary.movements, hasLength(2));
      expect(summary.balance, 950);
    });

    test('alta, actualización y baja notifican por el stream', () async {
      final added = repository.watchSummary().skip(1).first;
      await repository.addMovement(
        Movement(
          id: '',
          title: 'Almuerzo',
          category: 'Alimentación',
          amount: 20,
          type: MovementType.expense,
          date: DateTime(2026, 11, 4),
        ),
      );
      final afterAdd = await added;
      expect(afterAdd.movements, hasLength(3));
      final created = afterAdd.movements.firstWhere(
        (movement) => movement.title == 'Almuerzo',
      );
      expect(created.id, isNotEmpty);

      final updated = repository.watchSummary().skip(1).first;
      await repository.updateMovement(created.copyWith(title: 'Cena'));
      final afterUpdate = await updated;
      expect(
        afterUpdate.movements.firstWhere((m) => m.id == created.id).title,
        'Cena',
      );

      final removed = repository.watchSummary().skip(1).first;
      await repository.removeMovement(created.id);
      final afterRemove = await removed;
      expect(afterRemove.movements, hasLength(2));
    });

    test('actualizar un id inexistente lanza WalletDataException', () async {
      await expectLater(
        repository.updateMovement(
          Movement(
            id: 'no-existe',
            title: 'Fantasma',
            category: 'Otros',
            amount: 10,
            type: MovementType.expense,
            date: DateTime(2026, 11, 5),
          ),
        ),
        throwsA(isA<WalletDataException>()),
      );
    });

    test('vaciar el historial emite un resumen vacío', () async {
      final cleared = repository.watchSummary().skip(1).first;
      await repository.clearMovements();
      final summary = await cleared;

      expect(summary.isEmpty, isTrue);
    });
  });
}
