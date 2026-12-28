import 'package:equatable/equatable.dart';

/// Intenciones del clima.
sealed class WeatherEvent extends Equatable {
  const WeatherEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Solicita la lectura actual del clima.
final class WeatherLoadRequested extends WeatherEvent {
  const WeatherLoadRequested();
}

/// Solicita reintentar después de un fallo.
final class WeatherRetryRequested extends WeatherEvent {
  const WeatherRetryRequested();
}
