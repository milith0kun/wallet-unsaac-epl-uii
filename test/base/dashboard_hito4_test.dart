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

void main() {
  group('H4b · DashboardCalculator casos límite', () {
    test(
      'incluye límites de fecha por día ignorando horas y soporta rangos abiertos',
      () {
        final movements = <Movement>[
          Movement(
            id: 'before',
            title: 'Día previo',
            category: 'Otros',
            amount: 40,
            type: MovementType.expense,
            date: DateTime(2026, 5, 9, 23, 59, 59),
          ),
          Movement(
            id: 'start',
            title: 'Inicio exacto',
            category: 'Trabajo',
            amount: 500,
            type: MovementType.income,
            date: DateTime(2026, 5, 10, 0, 0, 1),
          ),
          Movement(
            id: 'end',
            title: 'Fin exacto',
            category: 'Alimentación',
            amount: 120,
            type: MovementType.expense,
            date: DateTime(2026, 5, 15, 23, 59, 59),
          ),
          Movement(
            id: 'after',
            title: 'Día posterior',
            category: 'Transporte',
            amount: 30,
            type: MovementType.expense,
            date: DateTime(2026, 5, 16, 0, 0, 1),
          ),
        ];

        // El filtro tiene horas distintas en los extremos; debe normalizar por día.
        final closed = DashboardCalculator.calculate(
          movements,
          filter: DashboardFilter(
            from: DateTime(2026, 5, 10, 18, 30),
            to: DateTime(2026, 5, 15, 8, 0),
          ),
        );
        expect(closed.count, 2);
        expect(closed.income, 500);
        expect(closed.expenses, 120);
        expect(closed.balance, 380);

        // Rango abierto solo con `from`.
        final fromOnly = DashboardCalculator.calculate(
          movements,
          filter: DashboardFilter(from: DateTime(2026, 5, 15, 12, 0)),
        );
        expect(fromOnly.count, 2);
        expect(fromOnly.expenses, 150);
        expect(fromOnly.balance, -150);

        // Rango abierto solo con `to`.
        final toOnly = DashboardCalculator.calculate(
          movements,
          filter: DashboardFilter(to: DateTime(2026, 5, 10, 6, 0)),
        );
        expect(toOnly.count, 2);
        expect(toOnly.income, 500);
        expect(toOnly.expenses, 40);
        expect(toOnly.balance, 460);
      },
    );

    test(
      'ordena cronológicamente meses de años distintos e incluye saldos negativos',
      () {
        final movements = <Movement>[
          Movement(
            id: 'feb-26-in',
            title: 'Beca',
            category: 'Beca',
            amount: 400,
            type: MovementType.income,
            date: DateTime(2026, 2, 14),
          ),
          Movement(
            id: 'dec-25-out',
            title: 'Libros',
            category: 'Estudios',
            amount: 180,
            type: MovementType.expense,
            date: DateTime(2025, 12, 20),
          ),
          Movement(
            id: 'jan-26-out',
            title: 'Matrícula',
            category: 'Estudios',
            amount: 250,
            type: MovementType.expense,
            date: DateTime(2026, 1, 5),
          ),
          Movement(
            id: 'jan-26-in',
            title: 'Tutoría',
            category: 'Trabajo',
            amount: 100,
            type: MovementType.income,
            date: DateTime(2026, 1, 18),
          ),
        ];

        final data = DashboardCalculator.calculate(movements);

        expect(data.monthlyBalance, const <MonthlyBalance>[
          MonthlyBalance(year: 2025, month: 12, balance: -180),
          MonthlyBalance(year: 2026, month: 1, balance: -150),
          MonthlyBalance(year: 2026, month: 2, balance: 400),
        ]);
        expect(data.monthlyBalance.map((item) => item.label).toList(), <String>[
          'dic 25',
          'ene 26',
          'feb 26',
        ]);
      },
    );

    test(
      'acepta mismo día con horas invertidas y conserva meses con saldo neto cero',
      () {
        final movements = <Movement>[
          Movement(
            id: 'same-day-in',
            title: 'Pago parcial',
            category: 'Trabajo',
            amount: 200,
            type: MovementType.income,
            date: DateTime(2026, 6, 10, 9, 15),
          ),
          Movement(
            id: 'same-day-out',
            title: 'Compra exacta',
            category: 'Alimentación',
            amount: 200,
            type: MovementType.expense,
            date: DateTime(2026, 6, 10, 21, 45),
          ),
          Movement(
            id: 'other-day',
            title: 'Otro día',
            category: 'Transporte',
            amount: 50,
            type: MovementType.expense,
            date: DateTime(2026, 6, 11, 8, 0),
          ),
        ];

        final data = DashboardCalculator.calculate(
          movements,
          filter: DashboardFilter(
            from: DateTime(2026, 6, 10, 18, 0),
            to: DateTime(2026, 6, 10, 8, 0),
          ),
        );

        expect(data.isEmpty, isFalse);
        expect(data.count, 2);
        expect(data.income, 200);
        expect(data.expenses, 200);
        expect(data.balance, 0);
        expect(data.expensesByCategory, const <CategoryTotal>[
          CategoryTotal(category: 'Alimentación', amount: 200),
        ]);
        expect(data.monthlyBalance, const <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 6, balance: 0),
        ]);
      },
    );
  });

  group('H4b · Gráficas en pantallas estrechas', () {
    testWidgets(
      'CategoryChart y MonthlyChart renderizan sin overflow en 320x320',
      (tester) async {
        tester.view.physicalSize = const Size(320, 320);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const longCategories = <CategoryTotal>[
          CategoryTotal(
            category: 'Alimentación y compras del mercado semanal',
            amount: 420,
          ),
          CategoryTotal(
            category: 'Transporte interprovincial y urbano',
            amount: 210,
          ),
          CategoryTotal(
            category: 'Materiales académicos y fotocopias',
            amount: 165,
          ),
          CategoryTotal(
            category: 'Servicios básicos de vivienda universitaria',
            amount: 140,
          ),
          CategoryTotal(
            category: 'Salud preventiva y medicamentos',
            amount: 85,
          ),
          CategoryTotal(
            category: 'Actividades culturales y recreación',
            amount: 45,
          ),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: CategoryChart(data: longCategories),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(PieChart), findsOneWidget);
        expect(find.byKey(const ValueKey('category-chart')), findsOneWidget);
        expect(find.textContaining('S/ 420.00'), findsOneWidget);

        const mixedMonths = <MonthlyBalance>[
          MonthlyBalance(year: 2025, month: 11, balance: -240),
          MonthlyBalance(year: 2025, month: 12, balance: 380),
          MonthlyBalance(year: 2026, month: 1, balance: -120),
          MonthlyBalance(year: 2026, month: 2, balance: 0),
          MonthlyBalance(year: 2026, month: 3, balance: 610),
          MonthlyBalance(year: 2026, month: 4, balance: -90),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: MonthlyChart(data: mixedMonths),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(BarChart), findsOneWidget);
        expect(find.byKey(const ValueKey('monthly-chart')), findsOneWidget);

        final barChart = tester.widget<BarChart>(find.byType(BarChart));
        expect(barChart.data.minY, lessThan(0));
        expect(barChart.data.maxY, greaterThan(0));
        expect(barChart.data.barGroups, hasLength(mixedMonths.length));
      },
    );

    testWidgets(
      'MonthlyChart maneja serie con todos los saldos en cero sin colapsar el eje Y',
      (tester) async {
        const zeroMonths = <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 1, balance: 0),
          MonthlyBalance(year: 2026, month: 2, balance: 0),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: MonthlyChart(data: zeroMonths),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final barChart = tester.widget<BarChart>(find.byType(BarChart));
        expect(barChart.data.minY, lessThan(barChart.data.maxY));
        expect(barChart.data.minY, lessThanOrEqualTo(0));
        expect(barChart.data.maxY, greaterThanOrEqualTo(0));
      },
    );

    testWidgets(
      'CategoryChart evita división por cero cuando el total es cero',
      (tester) async {
        const zeroCategories = <CategoryTotal>[
          CategoryTotal(category: 'Ajuste', amount: 0),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: CategoryChart(data: zeroCategories),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(PieChart), findsOneWidget);
        expect(find.textContaining('(0%)'), findsOneWidget);
      },
    );

    testWidgets(
      'CategoryChart construye secciones consistentes con valores y títulos por porcentaje',
      (tester) async {
        const categories = <CategoryTotal>[
          CategoryTotal(category: 'Alimentación', amount: 750),
          CategoryTotal(category: 'Transporte', amount: 200),
          CategoryTotal(category: 'Otros', amount: 50),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: CategoryChart(data: categories),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final pieChart = tester.widget<PieChart>(find.byType(PieChart));
        final sections = pieChart.data.sections;

        expect(sections, hasLength(categories.length));
        expect(sections[0].value, 750);
        expect(sections[0].showTitle, isTrue);
        expect(sections[0].title, '75%');
        expect(sections[1].value, 200);
        expect(sections[1].showTitle, isTrue);
        expect(sections[1].title, '20%');
        // 5% (< 8%) oculta el título sobre el arco pero se muestra en leyenda.
        expect(sections[2].value, 50);
        expect(sections[2].showTitle, isFalse);
        expect(sections[2].title, isEmpty);
        expect(find.textContaining('(5%)'), findsOneWidget);
      },
    );

    testWidgets(
      'MonthlyChart posiciona barras desde cero con colores distintos y soporta serie 100% negativa',
      (tester) async {
        const mixed = <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 1, balance: 250),
          MonthlyBalance(year: 2026, month: 2, balance: -150),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: MonthlyChart(data: mixed),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final mixedChart = tester.widget<BarChart>(find.byType(BarChart));
        final posRod = mixedChart.data.barGroups[0].barRods.single;
        final negRod = mixedChart.data.barGroups[1].barRods.single;
        expect(posRod.fromY, 0);
        expect(posRod.toY, 250);
        expect(negRod.fromY, 0);
        expect(negRod.toY, -150);
        expect(posRod.color, isNot(equals(negRod.color)));
        expect(
          mixedChart.data.barTouchData.touchTooltipData.getTooltipItem(
            mixedChart.data.barGroups[0],
            -1,
            posRod,
            0,
          ),
          isNull,
        );
        expect(
          mixedChart.data.barTouchData.touchTooltipData.getTooltipItem(
            mixedChart.data.barGroups[0],
            mixed.length,
            posRod,
            0,
          ),
          isNull,
        );

        const allNegative = <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 3, balance: -120),
          MonthlyBalance(year: 2026, month: 4, balance: -300),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: MonthlyChart(data: allNegative),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final negativeChart = tester.widget<BarChart>(find.byType(BarChart));
        expect(negativeChart.data.maxY, 0);
        expect(negativeChart.data.minY, lessThan(-300));
        expect(negativeChart.data.barGroups[0].barRods.single.fromY, 0);
        expect(negativeChart.data.barGroups[0].barRods.single.toY, -120);
        expect(negativeChart.data.barGroups[1].barRods.single.fromY, 0);
        expect(negativeChart.data.barGroups[1].barRods.single.toY, -300);

        const smallValues = <MonthlyBalance>[
          MonthlyBalance(year: 2026, month: 5, balance: 0.5),
          MonthlyBalance(year: 2026, month: 6, balance: 2.5),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: MonthlyChart(data: smallValues),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final renderedAxisTexts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byType(BarChart),
                matching: find.byType(Text),
              ),
            )
            .map((t) => t.data ?? '')
            .where((text) => text != 'may 26' && text != 'jun 26')
            .toList();
        expect(renderedAxisTexts, isNotEmpty);
        expect(renderedAxisTexts.toSet().length, renderedAxisTexts.length);
        expect(renderedAxisTexts.any((t) => t.contains('.')), isTrue);
      },
    );

    testWidgets(
      'CategoryChart (6 categorías) y MonthlyChart (24 meses) renderizan en ListView de 320 px sin excepciones',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const sixCategories = <CategoryTotal>[
          CategoryTotal(
            category: 'Alimentación diaria universitaria',
            amount: 340,
          ),
          CategoryTotal(
            category: 'Transporte urbano e interprovincial',
            amount: 180,
          ),
          CategoryTotal(
            category: 'Servicios de vivienda e internet',
            amount: 150,
          ),
          CategoryTotal(category: 'Libros, guías y fotocopias', amount: 110),
          CategoryTotal(category: 'Salud y farmacia preventiva', amount: 75),
          CategoryTotal(
            category: 'Recreación y actividades culturales',
            amount: 45,
          ),
        ];

        final twentyFourMonths = List<MonthlyBalance>.generate(24, (i) {
          final year = 2025 + (i ~/ 12);
          final month = (i % 12) + 1;
          final balance = i.isEven ? (i + 1) * 25.0 : -(i + 1) * 15.0;
          return MonthlyBalance(year: year, month: month, balance: balance);
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const CategoryChart(data: sixCategories),
                  const SizedBox(height: 16),
                  MonthlyChart(data: twentyFourMonths),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(PieChart), findsOneWidget);
        expect(find.byType(BarChart), findsOneWidget);

        final barChart = tester.widget<BarChart>(find.byType(BarChart));
        expect(barChart.data.barGroups, hasLength(24));
        final rodWidth = barChart.data.barGroups.first.barRods.single.width;
        expect(rodWidth, greaterThanOrEqualTo(3.0));
        expect(rodWidth, lessThan(8.0));
      },
    );
  });

  group('H4b · Interacción en DashboardPage', () {
    testWidgets(
      'al tocar ChoiceChip Ingresos y Egresos actualiza totales y estado vacío de CategoryChart',
      (tester) async {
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
                  repository: const DemoWeatherRepository(
                    latency: Duration.zero,
                  ),
                )..add(const WeatherLoadRequested()),
              ),
            ],
            child: const MaterialApp(home: DashboardPage()),
          ),
        );
        await tester.pumpAndSettle();

        // Estado inicial (Todos): ingresos 1500, egresos 500, balance 1000.
        expect(find.text('S/ 1,000.00'), findsOneWidget);
        expect(find.byType(PieChart), findsOneWidget);
        expect(find.byType(BarChart), findsOneWidget);

        // Filtrar solo ingresos: sin egresos -> CategoryChart muestra estado vacío.
        await tester.tap(find.widgetWithText(ChoiceChip, 'Ingresos'));
        await tester.pumpAndSettle();

        expect(find.text('S/ 1,500.00'), findsNWidgets(2));
        expect(find.text('S/ 0.00'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.byType(PieChart), findsNothing);
        expect(
          find.text('Sin gastos para el filtro seleccionado.'),
          findsOneWidget,
        );
        expect(find.byType(BarChart), findsOneWidget);

        // Filtrar solo egresos: balance negativo y CategoryChart vuelve a pintarse.
        await tester.tap(find.widgetWithText(ChoiceChip, 'Egresos'));
        await tester.pumpAndSettle();

        expect(find.text('S/ 0.00'), findsOneWidget);
        expect(find.text('S/ 500.00'), findsOneWidget);
        expect(find.text('-S/ 500.00'), findsOneWidget);
        expect(find.text('4'), findsOneWidget);
        expect(find.byType(PieChart), findsOneWidget);
        expect(find.byType(BarChart), findsOneWidget);
      },
    );
  });
}
