import 'package:wallet_unsaac/features/weather/domain/entities/weather_snapshot.dart';
import 'package:wallet_unsaac/features/weather/domain/repositories/weather_repository.dart';

/// Respaldo local del clima para trabajar sin conexión.
///
/// Se activa con `--dart-define=USE_LIVE_WEATHER=false` o en pruebas. Devuelve
/// una lectura estable de Cusco para que la interfaz y el panel puedan
/// verificarse sin depender de la red.
class DemoWeatherRepository implements WeatherRepository {
  const DemoWeatherRepository({
    this.snapshot = _sample,
    this.latency = const Duration(milliseconds: 200),
  });

  final WeatherSnapshot snapshot;
  final Duration latency;

  @override
  Future<WeatherSnapshot> fetchCurrent() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
    return snapshot;
  }

  static const WeatherSnapshot _sample = WeatherSnapshot(
    location: 'Cusco',
    temperatureC: 17.4,
    windKmh: 9.6,
    weatherCode: 2,
    description: 'Parcialmente nublado',
  );
}
