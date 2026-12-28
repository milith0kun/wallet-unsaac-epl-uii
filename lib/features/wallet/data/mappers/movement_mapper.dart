import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';

/// Traduce entre la entidad de dominio [Movement] y el documento de Firestore.
///
/// La entidad no importa Firebase. Toda la dependencia del SDK queda aislada
/// en esta clase y en el repositorio de datos. La fecha se guarda como
/// `Timestamp` para permitir ordenar y filtrar en el servidor.
abstract final class MovementMapper {
  static Map<String, Object?> toFirestore(Movement movement) {
    return <String, Object?>{
      'title': movement.title,
      'category': movement.category,
      'amount': movement.amount,
      'type': movement.type.name,
      'date': Timestamp.fromDate(movement.date),
    };
  }

  static Movement fromFirestore(String id, Map<String, dynamic> data) {
    final rawDate = data['date'];
    final DateTime date;
    if (rawDate is Timestamp) {
      date = rawDate.toDate();
    } else if (rawDate is DateTime) {
      date = rawDate;
    } else if (rawDate is int) {
      date = DateTime.fromMillisecondsSinceEpoch(rawDate);
    } else {
      date = DateTime.tryParse(rawDate?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
    }

    final rawType = data['type']?.toString();
    final type = MovementType.values.firstWhere(
      (candidate) => candidate.name == rawType,
      orElse: () => MovementType.expense,
    );

    return Movement(
      id: id,
      title: data['title']?.toString() ?? 'Movimiento sin título',
      category: data['category']?.toString() ?? 'Otros',
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      type: type,
      date: date,
    );
  }
}
