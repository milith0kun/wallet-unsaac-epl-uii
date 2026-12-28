import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/weather/domain/entities/weather_snapshot.dart';

import '../support/test_data.dart';

void main() {
  group('WeatherSnapshot', () {
    test('interpreta el bloque current de Open-Meteo', () {
      final snapshot = WeatherSnapshot.fromOpenMeteo(
        jsonDecode(openMeteoSuccessBody) as Map<String, dynamic>,
      );

      expect(snapshot.location, 'Cusco');
      expect(snapshot.temperatureC, 17.4);
      expect(snapshot.windKmh, 9.6);
      expect(snapshot.weatherCode, 2);
      expect(snapshot.description, 'Parcialmente nublado');
    });

    test('lanza FormatException si falta el bloque current', () {
      expect(
        () => WeatherSnapshot.fromOpenMeteo(const <String, dynamic>{}),
        throwsA(isA<FormatException>()),
      );
    });

    test('lanza FormatException si falta un campo obligatorio', () {
      expect(
        () => WeatherSnapshot.fromOpenMeteo(const <String, dynamic>{
          'current': <String, dynamic>{'temperature_2m': 17.4},
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('traduce códigos WMO conocidos y desconocidos', () {
      expect(WeatherSnapshot.descriptionForCode(0), 'Despejado');
      expect(WeatherSnapshot.descriptionForCode(2), 'Parcialmente nublado');
      expect(WeatherSnapshot.descriptionForCode(45), 'Niebla');
      expect(WeatherSnapshot.descriptionForCode(65), 'Lluvia');
      expect(WeatherSnapshot.descriptionForCode(95), 'Tormenta');
      expect(WeatherSnapshot.descriptionForCode(999), 'Variable');
    });
  });
}
