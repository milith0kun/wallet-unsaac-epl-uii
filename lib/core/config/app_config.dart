/// Configuración de ejecución de Wallet UNSAAC.
///
/// Los valores se inyectan en tiempo de compilación con `--dart-define`:
///
/// ```bash
/// flutter run --dart-define=USE_FIREBASE=true
/// flutter run --dart-define=USE_LIVE_WEATHER=false
/// ```
///
/// El valor por defecto es el **modo demo**: no requiere credenciales de
/// Firebase y usa repositorios en memoria. Así el laboratorio funciona incluso
/// sin conexión o sin un proyecto de Firebase configurado.
abstract final class AppConfig {
  /// Activa los adaptadores reales de Firebase Auth y Cloud Firestore.
  static const bool useFirebase = bool.fromEnvironment(
    'USE_FIREBASE',
    defaultValue: false,
  );

  /// Si es `false`, el clima se obtiene de [DemoWeatherRepository].
  static const bool useLiveWeather = bool.fromEnvironment(
    'USE_LIVE_WEATHER',
    defaultValue: true,
  );

  /// URL base de Open-Meteo. Se puede cambiar para pruebas o proxies.
  static const String openMeteoBaseUrl = String.fromEnvironment(
    'OPEN_METEO_BASE_URL',
    defaultValue: 'https://api.open-meteo.com',
  );

  /// Tiempo máximo de espera de la API del clima, en segundos.
  static const int weatherTimeoutSeconds = int.fromEnvironment(
    'WEATHER_TIMEOUT_SECONDS',
    defaultValue: 8,
  );

  static const Duration weatherTimeout = Duration(
    seconds: weatherTimeoutSeconds,
  );
}
