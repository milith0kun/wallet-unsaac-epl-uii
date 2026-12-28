// ---------------------------------------------------------------------------
// CONFIGURACIÓN DE FIREBASE
//
// Este archivo tiene la misma forma que genera `flutterfire configure`.
// Los valores "REEMPLAZAR_..." son marcadores de posición: mientras sigan
// presentes, la aplicación NO intenta inicializar Firebase y arranca en modo
// demo.
//
// Para conectar el release candidate a un proyecto real:
//   1. Crea el proyecto y registra la app Android (pe.edu.unsaac.wallet_unsaac).
//   2. Ejecuta:  flutterfire configure
//   3. Selecciona el proyecto y la plataforma android.
//   4. Este archivo se sobrescribe con la configuración real.
//   5. Ejecuta la app con:  flutter run --dart-define=USE_FIREBASE=true
//
// No escribas credenciales a mano ni subas archivos privados al repositorio.
// ---------------------------------------------------------------------------
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;

/// Configuración de Firebase por plataforma.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return android;
    }
    throw UnsupportedError(
      'Wallet UNSAAC se distribuye solo para Android. '
      'Plataforma detectada: $defaultTargetPlatform.',
    );
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'REEMPLAZAR_API_KEY',
    appId: 'REEMPLAZAR_APP_ID',
    messagingSenderId: 'REEMPLAZAR_MESSAGING_SENDER_ID',
    projectId: 'REEMPLAZAR_PROJECT_ID',
    storageBucket: 'REEMPLAZAR_PROJECT_ID.firebasestorage.app',
  );
}
