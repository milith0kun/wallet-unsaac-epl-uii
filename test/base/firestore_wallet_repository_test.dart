import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/wallet/data/mappers/movement_mapper.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/firestore_wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/wallet_summary.dart';
import 'package:wallet_unsaac/features/wallet/domain/errors/wallet_data_exception.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreWalletRepository repository;

  Movement sampleMovement({
    String id = '',
    String title = 'Almuerzo universitario',
    String category = 'Alimentación',
    double amount = 18.5,
    MovementType type = MovementType.expense,
    DateTime? date,
  }) {
    return Movement(
      id: id,
      title: title,
      category: category,
      amount: amount,
      type: type,
      date: date ?? DateTime(2026, 11, 12, 13, 30),
    );
  }

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = FirestoreWalletRepository(
      firestore: firestore,
      uidProvider: () => 'user-1',
    );
  });

  group('FirestoreWalletRepository', () {
    test(
      'addMovement no persiste el campo id en el documento y preserva id explícito',
      () async {
        await repository.addMovement(sampleMovement(title: 'Con id generado'));
        await repository.addMovement(
          sampleMovement(
            id: 'tx-personalizado',
            title: 'Con id explícito',
            type: MovementType.income,
            amount: 250,
            date: DateTime(2026, 11, 15),
          ),
        );

        final rawSnapshot = await firestore
            .collection('users')
            .doc('user-1')
            .collection('transactions')
            .get();
        expect(rawSnapshot.docs, hasLength(2));

        for (final doc in rawSnapshot.docs) {
          expect(doc.data().containsKey('id'), isFalse);
          expect(
            doc.data().keys,
            unorderedEquals(<String>[
              'title',
              'category',
              'amount',
              'type',
              'date',
            ]),
          );
          expect(doc.data()['date'], isA<Timestamp>());
        }

        final explicitDoc = await firestore
            .collection('users')
            .doc('user-1')
            .collection('transactions')
            .doc('tx-personalizado')
            .get();
        expect(explicitDoc.exists, isTrue);
        expect(explicitDoc.data()?['title'], 'Con id explícito');

        final summary = await repository.watchSummary().first;
        expect(
          summary.movements.map((m) => m.id),
          contains('tx-personalizado'),
        );
        expect(summary.movements.every((m) => m.id.isNotEmpty), isTrue);
      },
    );

    test(
      'addMovement con id de solo espacios genera un id limpio no vacío',
      () async {
        await repository.addMovement(
          sampleMovement(id: '   ', title: 'Espacios en id'),
        );

        final summary = await repository.watchSummary().first;
        expect(summary.movements, hasLength(1));
        final saved = summary.movements.single;
        expect(saved.id.trim(), isNotEmpty);
        expect(saved.id, equals(saved.id.trim()));
        expect(saved.id, isNot('   '));
        expect(saved.title, 'Espacios en id');

        final rawDoc = await firestore
            .collection('users')
            .doc('user-1')
            .collection('transactions')
            .doc(saved.id)
            .get();
        expect(rawDoc.exists, isTrue);
        expect(rawDoc.data()?.containsKey('id'), isFalse);
      },
    );

    test(
      'updateMovement con id vacío o inexistente lanza WalletDataException',
      () async {
        await expectLater(
          repository.updateMovement(sampleMovement(id: '')),
          throwsA(isA<WalletDataException>()),
        );
        await expectLater(
          repository.updateMovement(sampleMovement(id: '   ')),
          throwsA(isA<WalletDataException>()),
        );

        await expectLater(
          repository.updateMovement(sampleMovement(id: 'tx-inexistente')),
          throwsA(
            isA<WalletDataException>().having(
              (error) => error.message,
              'message',
              'El movimiento que intentas actualizar no existe.',
            ),
          ),
        );
      },
    );

    test(
      'removeMovement es idempotente con id inexistente o vacío y clearMovements no falla en colección vacía',
      () async {
        await expectLater(repository.removeMovement('tx-no-existe'), completes);
        await expectLater(repository.removeMovement('   '), completes);
        await expectLater(repository.clearMovements(), completes);

        final summary = await repository.watchSummary().first;
        expect(summary.isEmpty, isTrue);
      },
    );

    test(
      'clearMovements usa 0 batches en colección vacía, 1 con 3 docs y 2 con 505 docs',
      () async {
        final spyFirestore = _BatchSpyFirestore();
        final spyRepository = FirestoreWalletRepository(
          firestore: spyFirestore,
          uidProvider: () => 'user-1',
        );
        final collection = spyFirestore
            .collection('users')
            .doc('user-1')
            .collection('transactions');

        // Colección vacía: no debe abrir ni confirmar ningún batch.
        await spyRepository.clearMovements();
        expect(spyFirestore.batchCallCount, 0);

        // 3 documentos: exactamente 1 batch.
        for (var i = 0; i < 3; i++) {
          await collection
              .doc('small-$i')
              .set(MovementMapper.toFirestore(sampleMovement(title: 'S $i')));
        }
        await spyRepository.clearMovements();
        expect(spyFirestore.batchCallCount, 1);
        expect((await collection.get()).docs, isEmpty);

        // 505 documentos: exactamente 2 batches (500 + 5).
        spyFirestore.batchCallCount = 0;
        for (var i = 0; i < 505; i++) {
          await collection
              .doc('tx-$i')
              .set(MovementMapper.toFirestore(sampleMovement(title: 'Mov $i')));
        }
        expect((await collection.get()).docs, hasLength(505));

        await spyRepository.clearMovements();
        expect(spyFirestore.batchCallCount, 2);
        expect((await collection.get()).docs, isEmpty);
      },
    );

    test(
      'uidProvider dinámico cambia de sesión en la misma instancia y aísla clearMovements ante txId iguales',
      () async {
        var currentUid = '';
        final dynamicRepository = FirestoreWalletRepository(
          firestore: firestore,
          uidProvider: () => currentUid,
        );

        expect(
          () => dynamicRepository.watchSummary(),
          throwsA(isA<WalletDataException>()),
        );
        await expectLater(
          dynamicRepository.addMovement(sampleMovement(id: 'tx-comun')),
          throwsA(isA<WalletDataException>()),
        );

        currentUid = 'user-1';
        await dynamicRepository.addMovement(
          sampleMovement(
            id: 'tx-comun',
            title: 'Movimiento user-1',
            amount: 30,
          ),
        );

        currentUid = 'user-2';
        await dynamicRepository.addMovement(
          sampleMovement(
            id: 'tx-comun',
            title: 'Movimiento user-2',
            amount: 90,
          ),
        );

        final user2Before = await dynamicRepository.watchSummary().first;
        expect(user2Before.movements, hasLength(1));
        expect(user2Before.movements.single.title, 'Movimiento user-2');

        currentUid = 'user-1';
        await dynamicRepository.clearMovements();
        final user1After = await dynamicRepository.watchSummary().first;
        expect(user1After.isEmpty, isTrue);

        currentUid = 'user-2';
        final user2After = await dynamicRepository.watchSummary().first;
        expect(user2After.movements, hasLength(1));
        expect(user2After.movements.single.id, 'tx-comun');
        expect(user2After.movements.single.title, 'Movimiento user-2');
        expect(user2After.movements.single.amount, 90);
      },
    );

    test(
      'clearMovements envuelve FirebaseException en WalletDataException sin filtrar detalles internos',
      () async {
        final failingFirestore = _BatchSpyFirestore(
          batchError: FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
            message: 'internal-secret-stack-detail',
          ),
        );
        final failingRepository = FirestoreWalletRepository(
          firestore: failingFirestore,
          uidProvider: () => 'user-1',
        );
        await failingRepository.addMovement(sampleMovement(id: 'tx-perm'));

        await expectLater(
          failingRepository.clearMovements(),
          throwsA(
            isA<WalletDataException>()
                .having(
                  (error) => error.message,
                  'message',
                  'No tienes permisos para modificar esta billetera.',
                )
                .having(
                  (error) => error.message.contains('internal-secret'),
                  'no filtra mensaje interno',
                  isFalse,
                ),
          ),
        );
      },
    );

    test(
      'watchSummary, updateMovement, removeMovement y clearMovements con uid vacío lanzan WalletDataException',
      () async {
        final unauthenticatedRepository = FirestoreWalletRepository(
          firestore: firestore,
          uidProvider: () => '   ',
        );

        expect(
          () => unauthenticatedRepository.watchSummary(),
          throwsA(isA<WalletDataException>()),
        );
        await expectLater(
          unauthenticatedRepository.updateMovement(sampleMovement(id: 'tx-1')),
          throwsA(isA<WalletDataException>()),
        );
        await expectLater(
          unauthenticatedRepository.removeMovement('tx-1'),
          throwsA(isA<WalletDataException>()),
        );
        await expectLater(
          unauthenticatedRepository.removeMovement(''),
          throwsA(isA<WalletDataException>()),
        );
        await expectLater(
          unauthenticatedRepository.clearMovements(),
          throwsA(isA<WalletDataException>()),
        );
      },
    );

    test(
      'watchSummary emite cambios reactivos ante alta, edición y baja',
      () async {
        final emitted = <WalletSummary>[];
        final subscription = repository.watchSummary().listen(emitted.add);
        addTearDown(subscription.cancel);

        await pumpEventQueue();
        expect(emitted.last.isEmpty, isTrue);

        await repository.addMovement(
          sampleMovement(id: 'tx-react', title: 'Pasajes', amount: 12),
        );
        await pumpEventQueue();
        expect(emitted.last.movements, hasLength(1));
        expect(emitted.last.balance, -12);

        await repository.updateMovement(
          sampleMovement(
            id: 'tx-react',
            title: 'Beca',
            type: MovementType.income,
            amount: 300,
          ),
        );
        await pumpEventQueue();
        expect(emitted.last.movements.single.title, 'Beca');
        expect(emitted.last.balance, 300);

        await repository.removeMovement('tx-react');
        await pumpEventQueue();
        expect(emitted.last.isEmpty, isTrue);
      },
    );
  });

  group('MovementMapper.fromFirestore', () {
    test(
      'aplica fallback a expense ante type inválido o ausente y preserva income',
      () {
        final invalidType =
            MovementMapper.fromFirestore('tx-invalid', <String, dynamic>{
              'title': 'Dato legacy',
              'category': 'Otros',
              'amount': 45,
              'type': 'transferencia',
              'date': Timestamp.fromDate(DateTime(2026, 11, 1)),
            });
        final missingFields = MovementMapper.fromFirestore(
          'tx-empty',
          <String, dynamic>{},
        );
        final income =
            MovementMapper.fromFirestore('tx-income', <String, dynamic>{
              'title': 'Prácticas',
              'category': 'Trabajo',
              'amount': 800,
              'type': 'income',
              'date': Timestamp.fromDate(DateTime(2026, 11, 2)),
            });

        expect(invalidType.type, MovementType.expense);
        expect(invalidType.amount, 45.0);

        expect(missingFields.id, 'tx-empty');
        expect(missingFields.title, 'Movimiento sin título');
        expect(missingFields.category, 'Otros');
        expect(missingFields.amount, 0.0);
        expect(missingFields.type, MovementType.expense);
        expect(missingFields.date, DateTime.fromMillisecondsSinceEpoch(0));

        expect(income.type, MovementType.income);
      },
    );

    test(
      'parsea fechas en Timestamp, DateTime, milisegundos, ISO-8601 y fallback',
      () {
        final expected = DateTime(2026, 11, 10, 8, 15);
        final millis = expected.millisecondsSinceEpoch;
        final iso = expected.toIso8601String();

        final fromTimestamp = MovementMapper.fromFirestore(
          'tx-ts',
          <String, dynamic>{'date': Timestamp.fromDate(expected)},
        );
        final fromDateTime = MovementMapper.fromFirestore(
          'tx-dt',
          <String, dynamic>{'date': expected},
        );
        final fromMillis = MovementMapper.fromFirestore(
          'tx-ms',
          <String, dynamic>{'date': millis},
        );
        final fromIso = MovementMapper.fromFirestore(
          'tx-iso',
          <String, dynamic>{'date': iso},
        );
        final fromCorrupt = MovementMapper.fromFirestore(
          'tx-bad',
          <String, dynamic>{'date': 'fecha-no-valida'},
        );

        expect(fromTimestamp.date, expected);
        expect(fromDateTime.date, expected);
        expect(fromMillis.date, expected);
        expect(fromIso.date, expected);
        expect(fromCorrupt.date, DateTime.fromMillisecondsSinceEpoch(0));
      },
    );
  });
}

class _BatchSpyFirestore extends FakeFirebaseFirestore {
  _BatchSpyFirestore({this.batchError});

  final FirebaseException? batchError;
  int batchCallCount = 0;

  @override
  WriteBatch batch() {
    batchCallCount += 1;
    final error = batchError;
    if (error != null) {
      throw error;
    }
    return super.batch();
  }
}
