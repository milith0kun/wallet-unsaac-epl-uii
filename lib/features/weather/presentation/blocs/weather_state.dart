import 'package:equatable/equatable.dart';
import 'package:wallet_unsaac/features/weather/domain/entities/weather_snapshot.dart';

/// Estados del clima.
sealed class WeatherState extends Equatable {
  const WeatherState();

  @override
  List<Object?> get props => const <Object?>[];
}

final class WeatherInitial extends WeatherState {
  const WeatherInitial();
}

final class WeatherLoading extends WeatherState {
  const WeatherLoading();
}

final class WeatherReady extends WeatherState {
  const WeatherReady(this.snapshot);

  final WeatherSnapshot snapshot;

  @override
  List<Object?> get props => [snapshot];
}

final class WeatherFailure extends WeatherState {
  const WeatherFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
