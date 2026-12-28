/// Error de la capa de datos de la billetera.
///
/// El bloc no necesita conocer detalles de Firestore ni del almacenamiento:
/// recibe una excepción de dominio y emite un estado de error con un mensaje
/// estable para el usuario.
class WalletDataException implements Exception {
  const WalletDataException(this.message);

  final String message;

  @override
  String toString() => 'WalletDataException: $message';
}
