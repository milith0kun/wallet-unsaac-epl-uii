import 'package:firebase_core/firebase_core.dart';
import 'package:wallet_unsaac/firebase_options.dart';

/// Inicialización defensiva de Firebase.
///
/// El release candidate debe poder abrirse aunque todavía no exista un
/// proyecto de Firebase. Por eso se separa la detección de credenciales de la
/// inicialización efectiva. El modo demo no llama a esta clase.
abstract final class FirebaseBootstrap {
  /// `true` cuando `firebase_options.dart` fue generado por FlutterFire.
  static bool get isConfigured {
    try {
      final options = DefaultFirebaseOptions.currentPlatform;
      return options.apiKey.isNotEmpty &&
          !options.apiKey.startsWith('REEMPLAZAR') &&
          options.projectId.isNotEmpty &&
          !options.projectId.startsWith('REEMPLAZAR');
    } catch (_) {
      return false;
    }
  }

  /// Inicializa Firebase si hay configuración. Lanza [StateError] si se pidió
  /// el modo Firebase sin haber ejecutado `flutterfire configure`.
  static Future<void> initialize() async {
    if (!isConfigured) {
      throw StateError(
        'USE_FIREBASE=true, pero lib/firebase_options.dart aún contiene '
        'marcadores REEMPLAZAR_.... Ejecuta flutterfire configure o vuelve al '
        'modo demo.',
      );
    }
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
}
