import 'package:equatable/equatable.dart';

/// Usuario autenticado de Wallet UNSAAC.
///
/// Es una entidad de dominio: no contiene tokens, credenciales ni tipos de
/// Firebase. El adaptador de datos traduce el usuario de Firebase a esta clase
/// para que la presentación no dependa del SDK.
class AppUser extends Equatable {
  const AppUser({required this.uid, required this.email});

  final String uid;
  final String email;

  @override
  List<Object?> get props => [uid, email];
}
