import 'package:equatable/equatable.dart';

/// Lectura actual del clima para una ubicación.
///
/// Es una entidad de dominio: no contiene JSON, códigos HTTP ni tipos de
/// `http`. El repositorio se encarga de traducir la respuesta de Open-Meteo.
class WeatherSnapshot extends Equatable {
  const WeatherSnapshot({
    required this.location,
    required this.temperatureC,
    required this.windKmh,
    required this.weatherCode,
    required this.description,
  });

  final String location;
  final double temperatureC;
  final double windKmh;
  final int weatherCode;
  final String description;

  /// Construye una lectura a partir del bloque `current` de Open-Meteo.
  ///
  /// Lanza [FormatException] si falta un campo obligatorio o tiene un tipo
  /// inesperado. El repositorio convierte esa excepción en una excepción de
  /// dominio ([WeatherException]).
  static WeatherSnapshot fromOpenMeteo(
    Map<String, dynamic> json, {
    String location = 'Cusco',
  }) {
    final current = json['current'];
    if (current is! Map<String, dynamic>) {
      throw const FormatException('La respuesta no contiene el bloque current.');
    }

    final temperature = (current['temperature_2m'] as num?)?.toDouble();
    final wind = (current['wind_speed_10m'] as num?)?.toDouble();
    final code = (current['weather_code'] as num?)?.toInt();
    if (temperature == null || wind == null || code == null) {
      throw const FormatException(
        'Faltan temperature_2m, wind_speed_10m o weather_code.',
      );
    }

    return WeatherSnapshot(
      location: location,
      temperatureC: temperature,
      windKmh: wind,
      weatherCode: code,
      description: descriptionForCode(code),
    );
  }

  /// Traduce el código WMO de Open-Meteo a una descripción legible.
  ///
  /// La tabla se basa en la documentación oficial de Open-Meteo. Los grupos
  /// desconocidos se muestran como «Variable» en lugar de un código crudo.
  static String descriptionForCode(int code) {
    if (code == 0) return 'Despejado';
    if (code >= 1 && code <= 3) {
      return switch (code) {
        1 => 'Parcialmente despejado',
        2 => 'Parcialmente nublado',
        _ => 'Nublado',
      };
    }
    if (code == 45 || code == 48) return 'Niebla';
    if (code >= 51 && code <= 57) return 'Llovizna';
    if (code >= 61 && code <= 67) return 'Lluvia';
    if (code >= 71 && code <= 77) return 'Nieve';
    if (code >= 80 && code <= 82) return 'Chubascos';
    if (code == 85 || code == 86) return 'Chubascos de nieve';
    if (code >= 95 && code <= 99) return 'Tormenta';
    return 'Variable';
  }

  @override
  List<Object?> get props => [
    location,
    temperatureC,
    windKmh,
    weatherCode,
    description,
  ];
}
