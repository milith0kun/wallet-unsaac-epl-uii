import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wallet_unsaac/features/weather/domain/errors/weather_exception.dart';
import 'package:wallet_unsaac/features/weather/domain/repositories/weather_repository.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_event.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_state.dart';

/// Bloc que carga el clima y expone carga, éxito y error.
class WeatherBloc extends Bloc<WeatherEvent, WeatherState> {
  WeatherBloc({required WeatherRepository repository})
    : _repository = repository,
      super(const WeatherInitial()) {
    on<WeatherLoadRequested>(_onLoad);
    on<WeatherRetryRequested>(_onRetry);
  }

  final WeatherRepository _repository;

  Future<void> _onLoad(
    WeatherLoadRequested event,
    Emitter<WeatherState> emit,
  ) => _fetch(emit);

  Future<void> _onRetry(
    WeatherRetryRequested event,
    Emitter<WeatherState> emit,
  ) => _fetch(emit);

  Future<void> _fetch(Emitter<WeatherState> emit) async {
    emit(const WeatherLoading());
    try {
      final snapshot = await _repository.fetchCurrent();
      if (emit.isDone) return;
      emit(WeatherReady(snapshot));
    } on WeatherException catch (error) {
      if (emit.isDone) return;
      emit(WeatherFailure(error.message));
    } on Object {
      if (emit.isDone) return;
      emit(const WeatherFailure('No se pudo consultar el clima.'));
    }
  }
}
