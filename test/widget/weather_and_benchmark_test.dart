import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/core/utils/date_format.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_data.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_filter.dart';
import 'package:wallet_unsaac/features/dashboard/domain/services/dashboard_calculator.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/weather/domain/entities/weather_snapshot.dart';
import 'package:wallet_unsaac/features/weather/domain/errors/weather_exception.dart';
import 'package:wallet_unsaac/features/weather/domain/repositories/weather_repository.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_bloc.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_event.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_state.dart';

import '../support/test_data.dart';

void main() {
  group('WeatherBloc · errores no tipados, reintentos y close() en vuelo', () {
    blocTest<WeatherBloc, WeatherState>(
      'captura on Object (StateError) y emite mensaje genérico de fallo',
      build: () => WeatherBloc(
        repository: _QueuedWeatherRepository([
          () async => throw StateError('respuesta inesperada'),
        ]),
      ),
      act: (bloc) => bloc.add(const WeatherLoadRequested()),
      expect: () => const <WeatherState>[
        WeatherLoading(),
        WeatherFailure('No se pudo consultar el clima.'),
      ],
    );

    blocTest<WeatherBloc, WeatherState>(
      'emite carga y fallo nuevamente ante un reintento consecutivo fallido',
      build: () => WeatherBloc(
        repository: _QueuedWeatherRepository([
          () async => throw const WeatherTimeoutException(),
          () async => throw StateError('fallo consecutivo'),
        ]),
      ),
      act: (bloc) => bloc
        ..add(const WeatherLoadRequested())
        ..add(const WeatherRetryRequested()),
      expect: () => <WeatherState>[
        const WeatherLoading(),
        WeatherFailure(const WeatherTimeoutException().message),
        const WeatherLoading(),
        const WeatherFailure('No se pudo consultar el clima.'),
      ],
    );

    test(
      'no emite estados ni lanza excepción si close() ocurre durante petición en vuelo exitosa',
      () async {
        final completer = Completer<WeatherSnapshot>();
        final bloc = WeatherBloc(
          repository: _CompleterWeatherRepository(completer),
        );
        final emitted = <WeatherState>[];
        final subscription = bloc.stream.listen(emitted.add);
        addTearDown(subscription.cancel);

        bloc.add(const WeatherLoadRequested());
        await expectLater(bloc.stream, emits(const WeatherLoading()));

        await bloc.close();
        completer.complete(sampleWeather);
        await Future<void>.delayed(Duration.zero);

        expect(bloc.isClosed, isTrue);
        expect(bloc.state, const WeatherLoading());
        expect(emitted, const <WeatherState>[WeatherLoading()]);
      },
    );

    test(
      'no emite estados ni lanza excepción si close() ocurre antes de errores en vuelo',
      () async {
        for (final error in <Object>[
          const WeatherNetworkException(),
          StateError('error tardío'),
        ]) {
          final completer = Completer<WeatherSnapshot>();
          final bloc = WeatherBloc(
            repository: _CompleterWeatherRepository(completer),
          );

          bloc.add(const WeatherLoadRequested());
          await expectLater(bloc.stream, emits(const WeatherLoading()));

          await bloc.close();
          completer.completeError(error);
          await Future<void>.delayed(Duration.zero);

          expect(bloc.isClosed, isTrue);
          expect(bloc.state, const WeatherLoading());
        }
      },
    );

    test('eventos de clima soportan igualdad por valor', () {
      expect(
        const WeatherLoadRequested(),
        equals(const WeatherLoadRequested()),
      );
      expect(
        const WeatherRetryRequested(),
        equals(const WeatherRetryRequested()),
      );
      expect(
        const WeatherLoadRequested(),
        isNot(equals(const WeatherRetryRequested())),
      );
    });
  });

  group('DashboardData, DashboardFilter y utilidades de fecha', () {
    test('DashboardFilter expone hasDateFilter y props de Equatable', () {
      const none = DashboardFilter();
      final onlyFrom = DashboardFilter(from: DateTime(2026, 1, 1));
      final onlyTo = DashboardFilter(to: DateTime(2026, 12, 31));
      final fullA = DashboardFilter(
        type: MovementType.expense,
        from: DateTime(2026, 1, 1),
        to: DateTime(2026, 12, 31),
      );
      final fullB = DashboardFilter(
        type: MovementType.expense,
        from: DateTime(2026, 1, 1),
        to: DateTime(2026, 12, 31),
      );

      expect(none.hasDateFilter, isFalse);
      expect(onlyFrom.hasDateFilter, isTrue);
      expect(onlyTo.hasDateFilter, isTrue);
      expect(fullA, equals(fullB));
      expect(fullA, isNot(equals(none)));
    });

    test('DashboardData implementa igualdad por valor y empty consistente', () {
      final first = DashboardCalculator.calculate(sampleMovements);
      final second = DashboardCalculator.calculate(sampleMovements);

      expect(first, equals(second));
      expect(first, isNot(equals(const DashboardData.empty())));
      expect(const DashboardData.empty().isEmpty, isTrue);
      expect(
        formatDateRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)),
        '01/11/2026 – 30/11/2026',
      );
    });
  });

  group('Benchmark · DashboardCalculator con 1 000 movimientos', () {
    test(
      'calcula totales exactos, orden de categorías y 12 meses dentro del presupuesto de rendimiento',
      () {
        final movements = _buildDeterministicThousandMovements();
        expect(movements, hasLength(1000));

        final stopwatch = Stopwatch()..start();
        final data = DashboardCalculator.calculate(movements);
        stopwatch.stop();

        expect(data.isEmpty, isFalse);
        expect(data.count, 1000);
        expect(data.income, 50000);
        expect(data.expenses, 30000);
        expect(data.balance, 20000);

        // Orden descendente por monto con desempate alfabético ascendente.
        expect(data.expensesByCategory, const <CategoryTotal>[
          CategoryTotal(category: 'Alimentación', amount: 15000),
          CategoryTotal(category: 'Vivienda', amount: 10000),
          CategoryTotal(category: 'Educación', amount: 2500),
          CategoryTotal(category: 'Transporte', amount: 2500),
        ]);

        // 12 meses ordenados cronológicamente de ene 26 a dic 26.
        expect(data.monthlyBalance, hasLength(12));
        expect(data.monthlyBalance, const <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 1, balance: 1600),
          MonthlyBalance(year: 2026, month: 2, balance: 1600),
          MonthlyBalance(year: 2026, month: 3, balance: 1680),
          MonthlyBalance(year: 2026, month: 4, balance: 1680),
          MonthlyBalance(year: 2026, month: 5, balance: 1680),
          MonthlyBalance(year: 2026, month: 6, balance: 1680),
          MonthlyBalance(year: 2026, month: 7, balance: 1680),
          MonthlyBalance(year: 2026, month: 8, balance: 1680),
          MonthlyBalance(year: 2026, month: 9, balance: 1680),
          MonthlyBalance(year: 2026, month: 10, balance: 1680),
          MonthlyBalance(year: 2026, month: 11, balance: 1680),
          MonthlyBalance(year: 2026, month: 12, balance: 1680),
        ]);
        expect(data.monthlyBalance.map((m) => m.label).toList(), const <String>[
          'ene 26',
          'feb 26',
          'mar 26',
          'abr 26',
          'may 26',
          'jun 26',
          'jul 26',
          'ago 26',
          'sep 26',
          'oct 26',
          'nov 26',
          'dic 26',
        ]);

        // Presupuesto conservador para evitar falsos negativos en CI.
        expect(stopwatch.elapsedMilliseconds, lessThan(200));

        // Verifica también el cálculo filtrado sobre los 1 000 movimientos.
        final filteredWatch = Stopwatch()..start();
        final filtered = DashboardCalculator.calculate(
          movements,
          filter: DashboardFilter(
            type: MovementType.expense,
            from: DateTime(2026, 3, 1),
            to: DateTime(2026, 8, 31),
          ),
        );
        filteredWatch.stop();

        expect(filtered.count, 378);
        expect(filtered.income, 0);
        expect(filtered.expenses, 15120);
        expect(filtered.balance, -15120);
        expect(filtered.monthlyBalance, hasLength(6));
        expect(filteredWatch.elapsedMilliseconds, lessThan(200));
      },
    );
  });
}

List<Movement> _buildDeterministicThousandMovements() {
  return List<Movement>.generate(1000, (index) {
    final group = index ~/ 4;
    final slot = index % 4;
    final month = 12 - (group % 12);
    final day = (group % 28) + 1;
    final date = DateTime(2026, month, day);

    return switch (slot) {
      0 => Movement(
        id: 'bench-$index',
        title: 'Ingreso $index',
        category: group.isEven ? 'Trabajo' : 'Beca',
        amount: 200,
        type: MovementType.income,
        date: date,
      ),
      1 => Movement(
        id: 'bench-$index',
        title: 'Gasto alimentación $index',
        category: 'Alimentación',
        amount: 60,
        type: MovementType.expense,
        date: date,
      ),
      2 => Movement(
        id: 'bench-$index',
        title: 'Gasto vivienda $index',
        category: 'Vivienda',
        amount: 40,
        type: MovementType.expense,
        date: date,
      ),
      _ => Movement(
        id: 'bench-$index',
        title: 'Gasto variable $index',
        category: group.isEven ? 'Transporte' : 'Educación',
        amount: 20,
        type: MovementType.expense,
        date: date,
      ),
    };
  });
}

class _QueuedWeatherRepository implements WeatherRepository {
  _QueuedWeatherRepository(this._handlers);

  final List<Future<WeatherSnapshot> Function()> _handlers;
  int _index = 0;

  @override
  Future<WeatherSnapshot> fetchCurrent() {
    final handler = _handlers[_index];
    _index += 1;
    return handler();
  }
}

class _CompleterWeatherRepository implements WeatherRepository {
  _CompleterWeatherRepository(this._completer);

  final Completer<WeatherSnapshot> _completer;

  @override
  Future<WeatherSnapshot> fetchCurrent() => _completer.future;
}
