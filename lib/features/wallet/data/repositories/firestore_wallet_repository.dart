import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wallet_unsaac/features/wallet/data/mappers/movement_mapper.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/wallet_summary.dart';
import 'package:wallet_unsaac/features/wallet/domain/errors/wallet_data_exception.dart';
import 'package:wallet_unsaac/features/wallet/domain/repositories/wallet_repository.dart';

/// Repositorio de producción sobre Cloud Firestore.
///
/// Modelo de datos:
/// ```text
/// users/{uid}/transactions/{txId}
///   title:    string
///   category: string
///   amount:   number (positivo)
///   type:     "income" | "expense"
///   date:     Timestamp
/// ```
///
/// El `uid` se obtiene de [uidProvider], que en la aplicación lee el usuario
/// autenticado. El repositorio nunca acepta un `uid` desde la interfaz: la
/// ruta se deriva de la sesión. Las reglas de `firestore.rules` exigen que
/// `request.auth.uid == uid`.
class FirestoreWalletRepository implements WalletRepository {
  FirestoreWalletRepository({
    required FirebaseFirestore firestore,
    required String Function() uidProvider,
  }) : _firestore = firestore,
       _uidProvider = uidProvider;

  /// Límite máximo de operaciones por `WriteBatch` en Cloud Firestore.
  static const int _maxBatchOperations = 500;

  final FirebaseFirestore _firestore;
  final String Function() _uidProvider;

  String get _uid {
    final uid = _uidProvider().trim();
    if (uid.isEmpty) {
      throw const WalletDataException(
        'No hay una sesión activa para leer la billetera.',
      );
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('users').doc(_uid).collection('transactions');

  @override
  Stream<WalletSummary> watchSummary() {
    return _collection
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => WalletSummary(
            movements: snapshot.docs
                .map((doc) => MovementMapper.fromFirestore(doc.id, doc.data()))
                .toList(growable: false),
          ),
        );
  }

  @override
  Future<void> addMovement(Movement movement) async {
    final collection = _collection;
    final id = movement.id.trim();
    final docRef = id.isEmpty ? collection.doc() : collection.doc(id);
    try {
      await docRef.set(MovementMapper.toFirestore(movement));
    } on FirebaseException catch (error) {
      throw _mapWriteError(error, 'No se pudo registrar el movimiento.');
    }
  }

  @override
  Future<void> updateMovement(Movement movement) async {
    final collection = _collection;
    final id = movement.id.trim();
    if (id.isEmpty) {
      throw const WalletDataException(
        'El movimiento debe tener un identificador para actualizarse.',
      );
    }
    try {
      await collection.doc(id).update(MovementMapper.toFirestore(movement));
    } on FirebaseException catch (error) {
      if (error.code == 'not-found') {
        throw const WalletDataException(
          'El movimiento que intentas actualizar no existe.',
        );
      }
      throw _mapWriteError(error, 'No se pudo actualizar el movimiento.');
    }
  }

  @override
  Future<void> removeMovement(String movementId) async {
    final collection = _collection;
    final id = movementId.trim();
    if (id.isEmpty) return;
    try {
      await collection.doc(id).delete();
    } on FirebaseException catch (error) {
      throw _mapWriteError(error, 'No se pudo eliminar el movimiento.');
    }
  }

  @override
  Future<void> clearMovements() async {
    final collection = _collection;
    try {
      final snapshot = await collection.get();
      final docs = snapshot.docs;
      if (docs.isEmpty) return;

      for (var start = 0; start < docs.length; start += _maxBatchOperations) {
        final end = start + _maxBatchOperations < docs.length
            ? start + _maxBatchOperations
            : docs.length;
        final batch = _firestore.batch();
        for (var i = start; i < end; i++) {
          batch.delete(docs[i].reference);
        }
        await batch.commit();
      }
    } on FirebaseException catch (error) {
      throw _mapWriteError(error, 'No se pudo vaciar el historial.');
    }
  }

  WalletDataException _mapWriteError(
    FirebaseException error,
    String fallbackMessage,
  ) {
    return switch (error.code) {
      'permission-denied' || 'unauthenticated' => const WalletDataException(
        'No tienes permisos para modificar esta billetera.',
      ),
      'unavailable' || 'deadline-exceeded' => const WalletDataException(
        'No se pudo conectar con el servidor. Intenta de nuevo.',
      ),
      _ => WalletDataException(fallbackMessage),
    };
  }
}
