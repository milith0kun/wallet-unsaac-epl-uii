import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_data.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_filter.dart';
import 'package:wallet_unsaac/features/dashboard/domain/services/dashboard_calculator.dart';
import 'package:wallet_unsaac/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:wallet_unsaac/features/dashboard/presentation/widgets/category_chart.dart';
import 'package:wallet_unsaac/features/dashboard/presentation/widgets/monthly_chart.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/in_memory_wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_bloc.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_event.dart';
import 'package:wallet_unsaac/features/weather/data/repositories/demo_weather_repository.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_bloc.dart';
import 'package:wallet_unsaac/features/weather/presentation/blocs/weather_event.dart';

import '../support/test_data.dart';

/// Pruebas de aceptación del Hito 4b — Cálculo del panel y gráficas.
void main() {
  group('H4 · DashboardCalculator', () {
    test('calcula totales, categorías y serie mensual sin filtros', () {
      final data = DashboardCalculator.calculate(sampleMovements);

      expect(data.income, 1500);
      expect(data.expenses, 500);
      expect(data.balance, 1000);
      expect(data.count, 6);
      expect(
        data.expensesByCategory,
        const <CategoryTotal>[
          CategoryTotal(category: 'Alimentación', amount: 300),
          CategoryTotal(category: 'Transporte', amount: 200),
        ],
      );
      expect(
        data.monthlyBalance,
        const <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 10, balance: 300),
          MonthlyBalance(year: 2026, month: 11, balance: 700),
        ],
      );
    });

    test('filtra por tipo de movimiento', () {
      final income = DashboardCalculator.calculate(
        sampleMovements,
        filter: const DashboardFilter(type: MovementType.income),
      );
      expect(income.income, 1500);
      expect(income.expenses, 0);
      expect(income.balance, 1500);
      expect(income.count, 2);
      expect(income.expensesByCategory, isEmpty);
      expect(
        income.monthlyBalance,
        const <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 10, balance: 500),
          MonthlyBalance(year: 2026, month: 11, balance: 1000),
        ],
      );

      final expenses = DashboardCalculator.calculate(
        sampleMovements,
        filter: const DashboardFilter(type: MovementType.expense),
      );
      expect(expenses.income, 0);
      expect(expenses.expenses, 500);
      expect(expenses.balance, -500);
      expect(expenses.count, 4);
      expect(expenses.expensesByCategory, hasLength(2));
      expect(
        expenses.monthlyBalance,
        const <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 10, balance: -200),
          MonthlyBalance(year: 2026, month: 11, balance: -300),
        ],
      );
    });

    test('aplica un rango de fechas inclusivo por día', () {
      final data = DashboardCalculator.calculate(
        sampleMovements,
        filter: DashboardFilter(
          from: DateTime(2026, 11, 4),
          to: DateTime(2026, 11, 20),
        ),
      );

      expect(data.count, 2);
      expect(data.income, 0);
      expect(data.expenses, 200);
      expect(data.balance, -200);
      expect(
        data.expensesByCategory,
        const <CategoryTotal>[
          CategoryTotal(category: 'Transporte', amount: 200),
        ],
      );
      expect(
        data.monthlyBalance,
        const <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 11, balance: -200),
        ],
      );
    });

    test('combina filtro de tipo y de fechas', () {
      final data = DashboardCalculator.calculate(
        sampleMovements,
        filter: DashboardFilter(
          type: MovementType.expense,
          from: DateTime(2026, 11, 1),
          to: DateTime(2026, 11, 30),
        ),
      );

      expect(data.count, 3);
      expect(data.income, 0);
      expect(data.expenses, 300);
      expect(data.balance, -300);
      expect(
        data.expensesByCategory,
        const <CategoryTotal>[
          CategoryTotal(category: 'Transporte', amount: 200),
          CategoryTotal(category: 'Alimentación', amount: 100),
        ],
      );
      expect(
        data.monthlyBalance,
        const <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 11, balance: -300),
        ],
      );
    });

    test('un rango invertido o una lista vacía producen un panel vacío', () {
      final inverted = DashboardCalculator.calculate(
        sampleMovements,
        filter: DashboardFilter(
          from: DateTime(2026, 11, 20),
          to: DateTime(2026, 11, 1),
        ),
      );
      expect(inverted.isEmpty, isTrue);
      expect(inverted.count, 0);
      expect(inverted.expensesByCategory, isEmpty);

      final empty = DashboardCalculator.calculate(const <Movement>[]);
      expect(empty.isEmpty, isTrue);
      expect(empty.income, 0);
    });

    test('desempata categorías por nombre cuando el monto coincide', () {
      final data = DashboardCalculator.calculate(<Movement>[
        Movement(
          id: '1',
          title: 'Gasto Z',
          category: 'Zeta',
          amount: 50,
          type: MovementType.expense,
          date: DateTime(2026, 11, 1),
        ),
        Movement(
          id: '2',
          title: 'Gasto A',
          category: 'Alfa',
          amount: 50,
          type: MovementType.expense,
          date: DateTime(2026, 11, 2),
        ),
      ]);

      expect(
        data.expensesByCategory.map((item) => item.category).toList(),
        <String>['Alfa', 'Zeta'],
      );
    });
  });

  group('H4 · Gráficas', () {
    testWidgets('CategoryChart dibuja un PieChart con las categorías',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 320,
              child: CategoryChart(data: sampleCategoryTotals),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PieChart), findsOneWidget);
      expect(find.byKey(const ValueKey('category-chart')), findsOneWidget);
    });

    testWidgets('CategoryChart muestra un estado vacío', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 320,
              child: CategoryChart(data: <CategoryTotal>[]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PieChart), findsNothing);
      expect(
        find.text('Sin gastos para el filtro seleccionado.'),
        findsOneWidget,
      );
    });

    testWidgets('MonthlyChart dibuja un BarChart con los meses',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 320,
              child: MonthlyChart(data: sampleMonthlyBalances),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(BarChart), findsOneWidget);
      expect(find.byKey(const ValueKey('monthly-chart')), findsOneWidget);
    });

    testWidgets('MonthlyChart muestra un estado vacío', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 320,
              child: MonthlyChart(data: <MonthlyBalance>[]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(BarChart), findsNothing);
      expect(
        find.text('Sin movimientos para el periodo seleccionado.'),
        findsOneWidget,
      );
    });

    testWidgets('DashboardPage integra ambas gráficas con datos', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MovementsBloc>(
              create: (_) => MovementsBloc(
                repository: InMemoryWalletRepository(
                  latency: Duration.zero,
                  movements: sampleMovements,
                ),
              )..add(const MovementsStarted()),
            ),
            BlocProvider<WeatherBloc>(
              create: (_) => WeatherBloc(
                repository: const DemoWeatherRepository(latency: Duration.zero),
              )..add(const WeatherLoadRequested()),
            ),
          ],
          child: const MaterialApp(home: DashboardPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PieChart), findsOneWidget);
      expect(find.byType(BarChart), findsOneWidget);
    });
  });
}
