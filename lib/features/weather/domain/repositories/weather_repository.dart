import 'package:wallet_unsaac/features/weather/domain/entities/weather_snapshot.dart';

/// Contrato del servicio del clima.
///
/// La presentación depende de esta interfaz, no de `http` ni de Open-Meteo.
/// Implementaciones: [HttpWeatherRepository] (API real) y
/// [DemoWeatherRepository] (respaldo local para el laboratorio).
abstract interface class WeatherRepository {
  /// Obtiene la lectura actual. Lanza una [WeatherException] si falla.
  Future<WeatherSnapshot> fetchCurrent();
}
