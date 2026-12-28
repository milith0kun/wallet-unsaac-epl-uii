import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wallet_unsaac/features/weather/data/repositories/http_weather_repository.dart';
import 'package:wallet_unsaac/features/weather/domain/entities/weather_snapshot.dart';
import 'package:wallet_unsaac/features/weather/domain/errors/weather_exception.dart';
import 'package:wallet_unsaac/features/weather/domain/repositories/weather_repository.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_bloc.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_event.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_state.dart';

import '../support/test_data.dart';

/// Pruebas de aceptación del Hito 4a — Cliente REST y resiliencia.
void main() {
  group('H4 · HttpWeatherRepository', () {
    test('interpreta una respuesta 200 y consulta los parámetros de Cusco',
        () async {
      late Uri requested;
      final client = MockClient((request) async {
        requested = request.url;
        return http.Response(openMeteoSuccessBody, 200);
      });
      final repository = HttpWeatherRepository(
        client: client,
        timeout: const Duration(milliseconds: 100),
      );

      final snapshot = await repository.fetchCurrent();

      expect(snapshot.temperatureC, 17.4);
      expect(snapshot.windKmh, 9.6);
      expect(snapshot.description, 'Parcialmente nublado');
      expect(requested.path, '/v1/forecast');
      expect(requested.queryParameters['latitude'], '-13.5318');
      expect(requested.queryParameters['longitude'], '-71.9675');
      expect(
        requested.queryParameters['current'],
        'temperature_2m,wind_speed_10m,weather_code',
      );
      expect(requested.queryParameters['timezone'], 'America/Lima');
      repository.close();
    });

    test('un código HTTP distinto de 200 lanza WeatherHttpException', () async {
      final repository = HttpWeatherRepository(
        client: MockClient(
          (request) async => http.Response('Servicio caído', 503),
        ),
        timeout: const Duration(milliseconds: 100),
      );

      await expectLater(
        repository.fetchCurrent(),
        throwsA(
          isA<WeatherHttpException>().having(
            (error) => error.statusCode,
            'statusCode',
            503,
          ),
        ),
      );
      repository.close();
    });

    test('un timeout lanza WeatherTimeoutException', () async {
      final repository = HttpWeatherRepository(
        client: MockClient((request) async {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          return http.Response(openMeteoSuccessBody, 200);
        }),
        timeout: const Duration(milliseconds: 20),
      );

      await expectLater(
        repository.fetchCurrent(),
        throwsA(isA<WeatherTimeoutException>()),
      );
      repository.close();
    });

    test('un fallo de conexión lanza WeatherNetworkException', () async {
      final repository = HttpWeatherRepository(
        client: MockClient(
          (request) async => throw http.ClientException('sin red'),
        ),
        timeout: const Duration(milliseconds: 100),
      );

      await expectLater(
        repository.fetchCurrent(),
        throwsA(isA<WeatherNetworkException>()),
      );
      repository.close();
    });

    test('un cuerpo que no es JSON lanza WeatherFormatException', () async {
      final repository = HttpWeatherRepository(
        client: MockClient(
          (request) async => http.Response('<html>error</html>', 200),
        ),
        timeout: const Duration(milliseconds: 100),
      );

      await expectLater(
        repository.fetchCurrent(),
        throwsA(isA<WeatherFormatException>()),
      );
      repository.close();
    });

    test('un JSON sin los campos requeridos lanza WeatherFormatException',
        () async {
      final repository = HttpWeatherRepository(
        client: MockClient(
          (request) async => http.Response('{"current": {}}', 200),
        ),
        timeout: const Duration(milliseconds: 100),
      );

      await expectLater(
        repository.fetchCurrent(),
        throwsA(isA<WeatherFormatException>()),
      );
      repository.close();
    });
  });

  group('H4 · WeatherBloc', () {
    blocTest<WeatherBloc, WeatherState>(
      'reintenta después de un fallo y termina en éxito',
      build: () => WeatherBloc(repository: _FailThenSucceedWeatherRepository()),
      act: (bloc) async {
        bloc.add(const WeatherLoadRequested());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const WeatherRetryRequested());
      },
      wait: const Duration(milliseconds: 80),
      expect: () => [
        const WeatherLoading(),
        WeatherFailure(const WeatherTimeoutException().message),
        const WeatherLoading(),
        WeatherReady(sampleWeather),
      ],
    );
  });
}

class _FailThenSucceedWeatherRepository implements WeatherRepository {
  int _calls = 0;

  @override
  Future<WeatherSnapshot> fetchCurrent() async {
    _calls += 1;
    if (_calls == 1) {
      throw const WeatherTimeoutException();
    }
    return sampleWeather;
  }
}
