import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/firestore_wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/domain/errors/wallet_data_exception.dart';

/// Pruebas de aceptación del Hito 3 — Firestore, CRUD y aislamiento.
///
/// Usan `FakeFirebaseFirestore` para verificar la lógica del repositorio sin
/// credenciales reales ni red.
void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreWalletRepository repository;

  Movement movement({
    String id = '',
    String title = 'Almuerzo',
    String category = 'Alimentación',
    double amount = 25,
    MovementType type = MovementType.expense,
    DateTime? date,
  }) {
    return Movement(
      id: id,
      title: title,
      category: category,
      amount: amount,
      type: type,
      date: date ?? DateTime(2026, 11, 10),
    );
  }

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = FirestoreWalletRepository(
      firestore: firestore,
      uidProvider: () => 'user-1',
    );
  });

  group('H3 · FirestoreWalletRepository', () {
    test('watchSummary emite una colección vacía al inicio', () async {
      final summary = await repository.watchSummary().first;
      expect(summary.isEmpty, isTrue);
    });

    test('alta: escribe en users/{uid}/transactions y genera id', () async {
      await repository.addMovement(movement());

      final summary = await repository.watchSummary().first;
      expect(summary.movements, hasLength(1));
      final saved = summary.movements.single;
      expect(saved.id, isNotEmpty);
      expect(saved.title, 'Almuerzo');
      expect(saved.amount, 25);
      expect(saved.category, 'Alimentación');
      expect(saved.type, MovementType.expense);
      expect(saved.date, DateTime(2026, 11, 10));

      final raw = await firestore
          .collection('users')
          .doc('user-1')
          .collection('transactions')
          .get();
      expect(raw.docs, hasLength(1));
      expect(raw.docs.single.data()['title'], 'Almuerzo');
      expect(raw.docs.single.data()['type'], 'expense');
      expect(raw.docs.single.data()['date'], isNotNull);
    });

    test('lectura: ordena por fecha descendente', () async {
      await repository.addMovement(
        movement(title: 'Antiguo', date: DateTime(2026, 10, 1)),
      );
      await repository.addMovement(
        movement(title: 'Reciente', date: DateTime(2026, 11, 20)),
      );

      final summary = await repository.watchSummary().first;
      expect(
        summary.movements.map((item) => item.title).toList(),
        <String>['Reciente', 'Antiguo'],
      );
    });

    test('actualización: modifica el documento existente', () async {
      await repository.addMovement(movement(title: 'Original'));
      final created = (await repository.watchSummary().first).movements.single;

      await repository.updateMovement(
        created.copyWith(title: 'Actualizado', amount: 40),
      );

      final summary = await repository.watchSummary().first;
      expect(summary.movements.single.title, 'Actualizado');
      expect(summary.movements.single.amount, 40);
      expect(summary.balance, -40);
    });

    test('baja: elimina el documento', () async {
      await repository.addMovement(movement());
      final created = (await repository.watchSummary().first).movements.single;

      await repository.removeMovement(created.id);

      final summary = await repository.watchSummary().first;
      expect(summary.isEmpty, isTrue);
    });

    test('vaciar: elimina todos los documentos en un batch', () async {
      await repository.addMovement(movement(title: 'Uno'));
      await repository.addMovement(movement(title: 'Dos'));
      await repository.addMovement(movement(title: 'Tres'));

      await repository.clearMovements();

      final summary = await repository.watchSummary().first;
      expect(summary.isEmpty, isTrue);
    });

    test('aislamiento: otro usuario no ve los documentos de user-1', () async {
      await repository.addMovement(movement(title: 'Privado de user-1'));

      final otherRepository = FirestoreWalletRepository(
        firestore: firestore,
        uidProvider: () => 'user-2',
      );
      final otherSummary = await otherRepository.watchSummary().first;

      expect(otherSummary.isEmpty, isTrue);
    });

    test('sin usuario autenticado no permite operar', () async {
      final anonymousRepository = FirestoreWalletRepository(
        firestore: firestore,
        uidProvider: () => '',
      );

      await expectLater(
        anonymousRepository.addMovement(movement()),
        throwsA(isA<WalletDataException>()),
      );
    });
  });
}
