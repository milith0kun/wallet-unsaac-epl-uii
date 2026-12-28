import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wallet_unsaac/features/weather/data/repositories/http_weather_repository.dart';
import 'package:wallet_unsaac/features/weather/domain/errors/weather_exception.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_bloc.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_event.dart';
import 'package:wallet_unsaac/features/weather/presentation/widgets/weather_card.dart';

import '../support/test_data.dart';

void main() {
  group('HttpWeatherRepository · casos de borde', () {
    test(
      'código HTTP 401 lanza WeatherHttpException con statusCode y mensaje sin exponer el cuerpo',
      () async {
        final repository = HttpWeatherRepository(
          client: MockClient(
            (_) async => http.Response('{"detail":"raw-secret-token"}', 401),
          ),
          timeout: const Duration(milliseconds: 100),
        );
        addTearDown(repository.close);

        await expectLater(
          repository.fetchCurrent(),
          throwsA(
            isA<WeatherHttpException>()
                .having((e) => e.statusCode, 'statusCode', 401)
                .having(
                  (e) => e.message,
                  'message',
                  'El servicio del clima respondió con error 401. '
                      'Intenta más tarde.',
                )
                .having(
                  (e) => e.message,
                  'sin cuerpo crudo',
                  isNot(contains('raw-secret-token')),
                ),
          ),
        );
      },
    );

    test(
      'SocketException del cliente se convierte en WeatherNetworkException',
      () async {
        final repository = HttpWeatherRepository(
          client: MockClient(
            (_) async => throw const SocketException('No route to host'),
          ),
          timeout: const Duration(milliseconds: 100),
        );
        addTearDown(repository.close);

        await expectLater(
          repository.fetchCurrent(),
          throwsA(
            isA<WeatherNetworkException>().having(
              (e) => e.message,
              'message',
              const WeatherNetworkException().message,
            ),
          ),
        );
      },
    );

    test(
      'HttpException de dart:io se convierte en WeatherNetworkException',
      () async {
        final repository = HttpWeatherRepository(
          client: MockClient(
            (_) async => throw const HttpException('Connection closed'),
          ),
          timeout: const Duration(milliseconds: 100),
        );
        addTearDown(repository.close);

        await expectLater(
          repository.fetchCurrent(),
          throwsA(isA<WeatherNetworkException>()),
        );
      },
    );

    test(
      'cuerpo JSON válido que no es un mapa lanza WeatherFormatException',
      () async {
        for (final body in const <String>['[1, 2, 3]', '"ok"']) {
          final repository = HttpWeatherRepository(
            client: MockClient((_) async => http.Response(body, 200)),
            timeout: const Duration(milliseconds: 100),
          );
          addTearDown(repository.close);

          await expectLater(
            repository.fetchCurrent(),
            throwsA(isA<WeatherFormatException>()),
          );
        }
      },
    );

    test(
      'bloque current que no es mapa o tiene campos con tipo inválido lanza WeatherFormatException',
      () async {
        const invalidBodies = <String>[
          '{"current": "mal"}',
          '{"current": {"temperature_2m": "mal", "wind_speed_10m": 9.6, "weather_code": 2}}',
        ];
        for (final body in invalidBodies) {
          final repository = HttpWeatherRepository(
            client: MockClient((_) async => http.Response(body, 200)),
            timeout: const Duration(milliseconds: 100),
          );
          addTearDown(repository.close);

          await expectLater(
            repository.fetchCurrent(),
            throwsA(isA<WeatherFormatException>()),
          );
        }
      },
    );

    test(
      'excepción inesperada no clasificada lanza WeatherUnknownException',
      () async {
        final repository = HttpWeatherRepository(
          client: MockClient((_) async => throw StateError('boom')),
          timeout: const Duration(milliseconds: 100),
        );
        addTearDown(repository.close);

        await expectLater(
          repository.fetchCurrent(),
          throwsA(
            isA<WeatherUnknownException>()
                .having(
                  (e) => e.message,
                  'message',
                  const WeatherUnknownException().message,
                )
                .having(
                  (e) => e.message,
                  'sin detalle interno',
                  isNot(contains('boom')),
                ),
          ),
        );
      },
    );
  });

  group('WeatherCard · reintento desde estado de error', () {
    testWidgets(
      'muestra el mensaje de error y al pulsar Reintentar dispara WeatherRetryRequested y muestra los datos recuperados',
      (tester) async {
        var calls = 0;
        final repository = HttpWeatherRepository(
          client: MockClient((_) async {
            calls += 1;
            if (calls == 1) {
              throw const SocketException('Sin conexión');
            }
            return http.Response(openMeteoSuccessBody, 200);
          }),
          timeout: const Duration(milliseconds: 100),
        );
        final bloc = _RecordingWeatherBloc(repository: repository);
        addTearDown(() async {
          await bloc.close();
          repository.close();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BlocProvider<WeatherBloc>.value(
                value: bloc,
                child: const WeatherCard(),
              ),
            ),
          ),
        );

        bloc.add(const WeatherLoadRequested());
        await tester.pumpAndSettle();

        expect(find.text('Clima no disponible'), findsOneWidget);
        expect(
          find.text(const WeatherNetworkException().message),
          findsOneWidget,
        );
        expect(find.text('Reintentar'), findsOneWidget);

        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(bloc.recordedEvents, const <WeatherEvent>[
          WeatherLoadRequested(),
          WeatherRetryRequested(),
        ]);
        expect(calls, 2);
        expect(find.text('Clima no disponible'), findsNothing);
        expect(find.text('Cusco · 17.4 °C'), findsOneWidget);
        expect(
          find.text('Parcialmente nublado · viento 10 km/h'),
          findsOneWidget,
        );
      },
    );
  });
}

class _RecordingWeatherBloc extends WeatherBloc {
  _RecordingWeatherBloc({required super.repository});

  final List<WeatherEvent> recordedEvents = <WeatherEvent>[];

  @override
  void onEvent(WeatherEvent event) {
    recordedEvents.add(event);
    super.onEvent(event);
  }
}
