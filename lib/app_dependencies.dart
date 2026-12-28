import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wallet_unsaac/core/config/app_config.dart';
import 'package:wallet_unsaac/core/config/firebase_bootstrap.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/firebase_auth_repository.dart';
import 'package:wallet_unsaac/features/auth/domain/repositories/auth_repository.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/firestore_wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/in_memory_wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:wallet_unsaac/features/weather/data/repositories/demo_weather_repository.dart';
import 'package:wallet_unsaac/features/weather/data/repositories/http_weather_repository.dart';
import 'package:wallet_unsaac/features/weather/domain/repositories/weather_repository.dart';

/// Dependencias de la aplicación, inyectadas desde el punto de entrada.
///
/// Esta clase es el único lugar que decide qué adaptador concreto se usa:
/// demo (memoria + clima opcional) o Firebase (Auth + Firestore). Las
/// pantallas y los blocs solo ven las interfaces de dominio, lo que permite
/// probarlos con dobles y cambiar de modo sin tocarlos.
class AppDependencies {
  const AppDependencies({
    required this.authRepository,
    required this.walletRepository,
    required this.weatherRepository,
    required this.modeLabel,
  });

  final AuthRepository authRepository;
  final WalletRepository walletRepository;
  final WeatherRepository weatherRepository;
  final String modeLabel;

  /// Selecciona los adaptadores según `--dart-define`.
  ///
  /// - `USE_FIREBASE=false` (por defecto): modo demo local.
  /// - `USE_FIREBASE=true`: exige `firebase_options.dart` configurado.
  /// - `USE_LIVE_WEATHER=true` (por defecto): Open-Meteo real.
  static Future<AppDependencies> bootstrap() async {
    final weather = AppConfig.useLiveWeather
        ? HttpWeatherRepository(
            baseUrl: AppConfig.openMeteoBaseUrl,
            timeout: AppConfig.weatherTimeout,
          )
        : const DemoWeatherRepository();

    if (AppConfig.useFirebase) {
      await FirebaseBootstrap.initialize();
      final auth = FirebaseAuthRepository();
      final wallet = FirestoreWalletRepository(
        firestore: FirebaseFirestore.instance,
        uidProvider: () => auth.currentUser?.uid ?? '',
      );
      return AppDependencies(
        authRepository: auth,
        walletRepository: wallet,
        weatherRepository: weather,
        modeLabel: 'Firebase (producción)',
      );
    }

    return AppDependencies(
      authRepository: DemoAuthRepository(),
      walletRepository: InMemoryWalletRepository(),
      weatherRepository: weather,
      modeLabel: 'Modo demo local',
    );
  }

  /// Configuración rápida y determinista para pruebas de widgets.
  ///
  /// Usa latencia cero y clima local. Las pruebas pueden inyectar sus propios
  /// repositorios para simular fallos o datos específicos.
  factory AppDependencies.demo({
    AuthRepository? authRepository,
    WalletRepository? walletRepository,
    WeatherRepository? weatherRepository,
  }) {
    return AppDependencies(
      authRepository:
          authRepository ?? DemoAuthRepository(latency: Duration.zero),
      walletRepository:
          walletRepository ??
          InMemoryWalletRepository(latency: Duration.zero),
      weatherRepository:
          weatherRepository ?? const DemoWeatherRepository(latency: Duration.zero),
      modeLabel: 'Modo demo local',
    );
  }
}
