import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/weather/domain/entities/weather_snapshot.dart';
import 'package:wallet_unsaac/features/weather/domain/errors/weather_exception.dart';
import 'package:wallet_unsaac/features/weather/domain/repositories/weather_repository.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_bloc.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_event.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_state.dart';

import '../support/test_data.dart';

void main() {
  group('WeatherBloc', () {
    blocTest<WeatherBloc, WeatherState>(
      'emite carga y lectura lista',
      build: () => WeatherBloc(
        repository: _StubWeatherRepository(snapshot: sampleWeather),
      ),
      act: (bloc) => bloc.add(const WeatherLoadRequested()),
      expect: () => [
        const WeatherLoading(),
        WeatherReady(sampleWeather),
      ],
    );

    blocTest<WeatherBloc, WeatherState>(
      'emite fallo con el mensaje de dominio',
      build: () => WeatherBloc(
        repository: _StubWeatherRepository(
          error: const WeatherTimeoutException(),
        ),
      ),
      act: (bloc) => bloc.add(const WeatherLoadRequested()),
      expect: () => [
        const WeatherLoading(),
        WeatherFailure(const WeatherTimeoutException().message),
      ],
    );
  });
}

class _StubWeatherRepository implements WeatherRepository {
  _StubWeatherRepository({this.snapshot, this.error});

  final WeatherSnapshot? snapshot;
  final WeatherException? error;

  @override
  Future<WeatherSnapshot> fetchCurrent() async {
    final failure = error;
    if (failure != null) throw failure;
    return snapshot!;
  }
}
