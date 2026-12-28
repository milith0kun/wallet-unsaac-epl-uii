import 'package:firebase_auth/firebase_auth.dart';
import 'package:wallet_unsaac/features/auth/domain/errors/auth_exception.dart';

/// Mensajes estables que la interfaz muestra al usuario.
///
/// Se centralizan para que las pruebas y la pantalla usen el mismo texto. No
/// se muestra el mensaje crudo de Firebase: suele estar en inglés y puede
/// filtrar detalles internos.
abstract final class AuthErrorMessages {
  static const String invalidEmail =
      'El correo electrónico no tiene un formato válido.';
  static const String invalidCredentials =
      'Correo o contraseña incorrectos.';
  static const String emailAlreadyInUse =
      'Ya existe una cuenta con ese correo electrónico.';
  static const String weakPassword =
      'La contraseña debe tener al menos 6 caracteres.';
  static const String tooManyRequests =
      'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
  static const String network =
      'Sin conexión. Revisa tu internet e inténtalo de nuevo.';
  static const String userDisabled =
      'La cuenta está deshabilitada. Contacta al administrador.';
  static const String unknown =
      'No se pudo completar la autenticación. Intenta nuevamente.';
}

/// Traduce errores de Firebase Auth y del repositorio demo a mensajes
/// accionables para el usuario.
///
/// Los códigos de Firebase están documentados en
/// https://firebase.google.com/docs/auth/flutter/errors. El mensaje de
/// `user-not-found`, `wrong-password` e `invalid-credential` es deliberadamente
/// el mismo para no revelar si un correo está registrado.
abstract final class AuthErrorMapper {
  static String messageFor(Object error) {
    final String? code = switch (error) {
      AuthException(:final code) => code,
      FirebaseAuthException(:final code) => code,
      _ => null,
    };

    if (code == null) return AuthErrorMessages.unknown;

    // TODO(hito2): traduce los códigos de autenticación a los mensajes de
    // AuthErrorMessages. Incluye al menos: invalid-email, user-not-found,
    // wrong-password, invalid-credential, email-already-in-use,
    // weak-password, too-many-requests, network-request-failed y
    // user-disabled. Cualquier otro código debe devolver `unknown`.
    return AuthErrorMessages.unknown;
  }
}
