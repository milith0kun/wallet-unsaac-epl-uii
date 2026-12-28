import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wallet_unsaac/features/weather/domain/entities/weather_snapshot.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_bloc.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_event.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_state.dart';

/// Tarjeta que representa el clima de Cusco en el panel.
///
/// Muestra los tres estados de una integración REST: carga, éxito y error con
/// acción de reintento. No conoce HTTP ni Open-Meteo; solo el estado del bloc.
class WeatherCard extends StatelessWidget {
  const WeatherCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('weather-card'),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: BlocBuilder<WeatherBloc, WeatherState>(
          builder: (context, state) {
            return switch (state) {
              WeatherInitial() => _InitialContent(),
              WeatherLoading() => const _LoadingContent(),
              WeatherReady(:final snapshot) => _ReadyContent(snapshot),
              WeatherFailure(:final message) => _FailureContent(message),
            };
          },
        ),
      ),
    );
  }
}

class _InitialContent extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.cloud_outlined),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'El clima se cargará cuando abras el panel.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _LoadingContent extends StatelessWidget {
  const _LoadingContent();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        SizedBox(width: 14),
        Text('Consultando el clima de Cusco…'),
      ],
    );
  }
}

class _ReadyContent extends StatelessWidget {
  const _ReadyContent(this.snapshot);

  final WeatherSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(Icons.wb_cloudy_outlined, color: theme.colorScheme.primary),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${snapshot.location} · ${snapshot.temperatureC.toStringAsFixed(1)} °C',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${snapshot.description} · viento ${snapshot.windKmh.toStringAsFixed(0)} km/h',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Actualizar clima',
          onPressed: () =>
              context.read<WeatherBloc>().add(const WeatherLoadRequested()),
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }
}

class _FailureContent extends StatelessWidget {
  const _FailureContent(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.cloud_off_outlined, color: theme.colorScheme.error),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Clima no disponible',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(message, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: () => context.read<WeatherBloc>().add(
            const WeatherRetryRequested(),
          ),
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      ],
    );
  }
}
