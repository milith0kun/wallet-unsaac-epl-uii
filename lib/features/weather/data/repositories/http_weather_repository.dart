import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:wallet_unsaac/features/weather/domain/entities/weather_snapshot.dart';
import 'package:wallet_unsaac/features/weather/domain/errors/weather_exception.dart';
import 'package:wallet_unsaac/features/weather/domain/repositories/weather_repository.dart';

/// Cliente HTTP de Open-Meteo.
///
/// Endpoint usado (no requiere API key):
/// `GET /v1/forecast?latitude=-13.5318&longitude=-71.9675&current=temperature_2m,wind_speed_10m,weather_code&timezone=America/Lima`
///
/// El cliente se inyecta por constructor para poder probar con `MockClient`.
class HttpWeatherRepository implements WeatherRepository {
  HttpWeatherRepository({
    http.Client? client,
    String baseUrl = 'https://api.open-meteo.com',
    Duration timeout = const Duration(seconds: 8),
    double latitude = -13.5318,
    double longitude = -71.9675,
    String location = 'Cusco',
  }) : _client = client ?? http.Client(),
       _baseUrl = baseUrl,
       _timeout = timeout,
       _latitude = latitude,
       _longitude = longitude,
       _location = location;

  final http.Client _client;
  final String _baseUrl;
  final Duration _timeout;
  final double _latitude;
  final double _longitude;
  final String _location;

  Uri get _uri => Uri.parse(_baseUrl).replace(
    path: '/v1/forecast',
    queryParameters: <String, String>{
      'latitude': _latitude.toString(),
      'longitude': _longitude.toString(),
      'current': 'temperature_2m,wind_speed_10m,weather_code',
      'timezone': 'America/Lima',
    },
  );

  /// TODO(hito4): implementar el manejo robusto de la petición:
  /// - aplicar `_timeout` con `.timeout(_timeout)`;
  /// - un código distinto de 200 debe lanzar [WeatherHttpException];
  /// - `TimeoutException` debe convertirse en [WeatherTimeoutException];
  /// - `http.ClientException`/`SocketException` en [WeatherNetworkException];
  /// - un JSON inválido o incompleto en [WeatherFormatException];
  /// - cualquier otro fallo en [WeatherUnknownException].
  ///
  /// La versión base solo contempla el caso feliz y colapsa todos los errores
  /// en [WeatherUnknownException].
  @override
  Future<WeatherSnapshot> fetchCurrent() async {
    try {
      final response = await _client.get(_uri).timeout(_timeout);
      if (response.statusCode != 200) {
        throw const WeatherUnknownException();
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const WeatherFormatException();
      }
      return WeatherSnapshot.fromOpenMeteo(decoded, location: _location);
    } on WeatherException {
      rethrow;
    } catch (_) {
      throw const WeatherUnknownException();
    }
  }

  /// Cierra el cliente HTTP. Útil en pruebas y al liberar recursos.
  void close() => _client.close();
}
