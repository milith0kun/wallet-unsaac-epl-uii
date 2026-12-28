import 'package:cloud_firestore/cloud_firestore.dart';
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
/// ruta se deriva de la sesión. Las reglas de `firestore.rules` deben exigir
/// que `request.auth.uid == uid`.
///
/// TODO(hito3): implementar los cinco métodos. La versión base lanza
/// [UnimplementedError] para que las pruebas de aceptación fallen de forma
/// explícita. La app en modo demo no usa esta clase.
class FirestoreWalletRepository implements WalletRepository {
  FirestoreWalletRepository({
    required FirebaseFirestore firestore,
    required String Function() uidProvider,
  }) : _firestore = firestore,
       _uidProvider = uidProvider;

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
    // TODO(hito3): consultar la colección ordenada por `date` descendente y
    // mapear cada documento con MovementMapper. Debe emitir también cuando la
    // colección está vacía.
    final collection = _collection;
    throw UnimplementedError('TODO(hito3): watchSummary (${collection.path})');
  }

  @override
  Future<void> addMovement(Movement movement) async {
    // TODO(hito3): si el movimiento no trae id, generar uno con `doc()`;
    // escribir con MovementMapper.toFirestore. No guardar el id dentro del
    // documento: el id del documento es la fuente de verdad.
    throw UnimplementedError('TODO(hito3): addMovement');
  }

  @override
  Future<void> updateMovement(Movement movement) async {
    // TODO(hito3): validar que el id exista y actualizar el documento con
    // `update`. Si no existe, propagar un error para que el bloc muestre el
    // estado de fallo.
    throw UnimplementedError('TODO(hito3): updateMovement');
  }

  @override
  Future<void> removeMovement(String movementId) async {
    // TODO(hito3): eliminar el documento. La operación debe ser idempotente.
    throw UnimplementedError('TODO(hito3): removeMovement');
  }

  @override
  Future<void> clearMovements() async {
    // TODO(hito3): eliminar todos los documentos del usuario en un batch.
    throw UnimplementedError('TODO(hito3): clearMovements');
  }
}
