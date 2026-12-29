import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wallet_unsaac/core/router/app_routes.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/in_memory_wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/wallet_summary.dart';
import 'package:wallet_unsaac/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_bloc.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_event.dart';
import 'package:wallet_unsaac/features/wallet/presentation/pages/movement_form_page.dart';
import 'package:wallet_unsaac/features/wallet/presentation/pages/wallet_home_page.dart';

void main() {
  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  GoRouter buildWalletRouter() {
    return GoRouter(
      initialLocation: AppRoutes.wallet,
      routes: [
        GoRoute(
          path: AppRoutes.wallet,
          builder: (context, state) => const WalletHomePage(),
        ),
        GoRoute(
          path: AppRoutes.movementNew,
          builder: (context, state) => const MovementFormPage(),
        ),
        GoRoute(
          path: AppRoutes.movementPattern,
          builder: (context, state) =>
              MovementFormPage(movementId: state.pathParameters['id']),
        ),
      ],
    );
  }

  Future<GoRouter> pumpWalletApp(
    WidgetTester tester, {
    required WalletRepository repository,
  }) async {
    configureViewport(tester);
    final router = buildWalletRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider<MovementsBloc>(
        create: (_) =>
            MovementsBloc(repository: repository)
              ..add(const MovementsStarted()),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  group('MovementFormPage · modo alta', () {
    testWidgets(
      'valida campos vacíos/inválidos, cambia a Ingreso, selecciona categoría y emite en InMemoryWalletRepository',
      (tester) async {
        final repository = InMemoryWalletRepository(
          latency: Duration.zero,
          seedDemo: false,
        );
        addTearDown(repository.dispose);

        final emittedSummaries = <WalletSummary>[];
        final subscription = repository.watchSummary().listen(
          emittedSummaries.add,
        );
        addTearDown(subscription.cancel);

        await pumpWalletApp(tester, repository: repository);

        await tester.tap(find.text('Nuevo movimiento'));
        await tester.pumpAndSettle();

        expect(find.text('Nuevo movimiento'), findsOneWidget);
        expect(find.text('Registrar movimiento'), findsOneWidget);

        // Campos vacíos.
        await tester.tap(find.byKey(const ValueKey('movement-save')));
        await tester.pump();

        expect(
          find.text('Escribe una descripción de al menos 3 caracteres.'),
          findsOneWidget,
        );
        expect(find.text('Ingresa un monto mayor a cero.'), findsOneWidget);

        // Descripción < 3 caracteres y monto <= 0.
        await tester.enterText(
          find.byKey(const ValueKey('movement-title')),
          'ab',
        );
        await tester.enterText(
          find.byKey(const ValueKey('movement-amount')),
          '0',
        );
        await tester.tap(find.byKey(const ValueKey('movement-save')));
        await tester.pump();

        expect(
          find.text('Escribe una descripción de al menos 3 caracteres.'),
          findsOneWidget,
        );
        expect(find.text('Ingresa un monto mayor a cero.'), findsOneWidget);

        // Monto excesivo (> 1 000 000).
        await tester.enterText(
          find.byKey(const ValueKey('movement-title')),
          'Beca de investigación',
        );
        await tester.enterText(
          find.byKey(const ValueKey('movement-amount')),
          '1500000',
        );
        await tester.tap(find.byKey(const ValueKey('movement-save')));
        await tester.pump();

        expect(find.text('El monto parece demasiado alto.'), findsOneWidget);

        // Cambia tipo a Ingreso, corrige monto (con coma decimal), elige categoría y fecha.
        await tester.tap(find.text('Ingreso'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('movement-amount')),
          '425,50',
        );

        await tester.tap(find.byKey(const ValueKey('movement-category')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Beca').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.calendar_today_outlined));
        await tester.pumpAndSettle();
        expect(find.text('Fecha del movimiento'), findsOneWidget);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('movement-save')));
        await tester.pumpAndSettle();

        // Regresa a WalletHomePage y refleja el ingreso registrado.
        expect(find.text('Movimientos recientes'), findsOneWidget);
        expect(find.text('Beca de investigación'), findsOneWidget);
        expect(find.text('+S/ 425.50'), findsOneWidget);

        // Verifica la emisión reactiva del repositorio en memoria.
        expect(emittedSummaries.last.movements, hasLength(1));
        final saved = emittedSummaries.last.movements.single;
        expect(saved.id, isNotEmpty);
        expect(saved.title, 'Beca de investigación');
        expect(saved.amount, 425.5);
        expect(saved.type, MovementType.income);
        expect(saved.category, 'Beca');
      },
    );
  });

  group('MovementFormPage · modo edición', () {
    testWidgets(
      'precarga datos del movementId existente, edita título/monto y actualiza la lista',
      (tester) async {
        final initialMovements = <Movement>[
          Movement(
            id: 'tx-edit-1',
            title: 'Almuerzo universitario',
            category: 'Alimentación',
            amount: 12.5,
            type: MovementType.expense,
            date: DateTime(2026, 11, 5),
          ),
          Movement(
            id: 'tx-edit-2',
            title: 'Tutoría semanal',
            category: 'Trabajo',
            amount: 180,
            type: MovementType.income,
            date: DateTime(2026, 11, 1),
          ),
        ];
        final repository = InMemoryWalletRepository(
          latency: Duration.zero,
          movements: initialMovements,
        );
        addTearDown(repository.dispose);

        WalletSummary? latestSummary;
        final subscription = repository.watchSummary().listen(
          (summary) => latestSummary = summary,
        );
        addTearDown(subscription.cancel);

        await pumpWalletApp(tester, repository: repository);

        // Abre edición desde el menú contextual del movimiento.
        await tester.tap(find.byTooltip('Acciones del movimiento').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Editar'));
        await tester.pumpAndSettle();

        expect(find.text('Editar movimiento'), findsOneWidget);
        expect(find.text('Guardar cambios'), findsOneWidget);

        final titleField = tester.widget<TextFormField>(
          find.byKey(const ValueKey('movement-title')),
        );
        final amountField = tester.widget<TextFormField>(
          find.byKey(const ValueKey('movement-amount')),
        );
        expect(titleField.controller?.text, 'Almuerzo universitario');
        expect(amountField.controller?.text, '12.50');
        expect(find.text('Alimentación'), findsOneWidget);

        // Edita título y monto y guarda cambios.
        await tester.enterText(
          find.byKey(const ValueKey('movement-title')),
          'Almuerzo y jugo natural',
        );
        await tester.enterText(
          find.byKey(const ValueKey('movement-amount')),
          '18.00',
        );
        await tester.tap(find.byKey(const ValueKey('movement-save')));
        await tester.pumpAndSettle();

        expect(find.text('Movimientos recientes'), findsOneWidget);
        expect(find.text('Almuerzo y jugo natural'), findsOneWidget);
        expect(find.text('-S/ 18.00'), findsOneWidget);
        expect(find.text('Almuerzo universitario'), findsNothing);

        expect(latestSummary, isNotNull);
        expect(latestSummary!.movements, hasLength(2));
        final updated = latestSummary!.movements.firstWhere(
          (item) => item.id == 'tx-edit-1',
        );
        expect(updated.title, 'Almuerzo y jugo natural');
        expect(updated.amount, 18.0);
        expect(updated.category, 'Alimentación');
      },
    );

    testWidgets(
      'con movementId inexistente muestra aviso y el botón Volver regresa a la billetera',
      (tester) async {
        final repository = InMemoryWalletRepository(
          latency: Duration.zero,
          seedDemo: false,
        );
        addTearDown(repository.dispose);

        final router = await pumpWalletApp(tester, repository: repository);

        unawaited(router.push(AppRoutes.movement('tx-inexistente')));
        await tester.pumpAndSettle();

        expect(find.text('Editar movimiento'), findsOneWidget);
        expect(
          find.text('El movimiento ya no existe. Puede haber sido eliminado.'),
          findsOneWidget,
        );
        expect(find.text('Volver'), findsOneWidget);

        await tester.tap(find.text('Volver'));
        await tester.pumpAndSettle();

        expect(find.text('Wallet UNSAAC'), findsOneWidget);
        expect(find.text('Movimientos recientes'), findsOneWidget);
      },
    );
  });

  group('WalletHomePage · estados y diálogos', () {
    testWidgets('renderiza estado vacío cuando no hay movimientos', (
      tester,
    ) async {
      final repository = InMemoryWalletRepository(
        latency: Duration.zero,
        seedDemo: false,
      );
      addTearDown(repository.dispose);

      await pumpWalletApp(tester, repository: repository);

      expect(find.text('Aún no hay movimientos registrados.'), findsOneWidget);
      expect(
        find.text(
          'Pulsa «Nuevo movimiento» para registrar tu primer ingreso o egreso.',
        ),
        findsOneWidget,
      );
      expect(find.text('Vaciar'), findsNothing);
    });

    testWidgets(
      'renderiza estado de error y recupera la lista con Reintentar',
      (tester) async {
        final repository = _FlakyWalletRepository(
          recoveredSummary: WalletSummary(
            movements: <Movement>[
              Movement(
                id: 'tx-rec-1',
                title: 'Ingreso recuperado',
                category: 'Beca',
                amount: 300,
                type: MovementType.income,
                date: DateTime(2026, 11, 10),
              ),
            ],
          ),
        );

        await pumpWalletApp(tester, repository: repository);

        expect(find.text(MovementsBloc.loadFailureMessage), findsOneWidget);
        expect(find.text('Reintentar'), findsOneWidget);

        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(find.text('Ingreso recuperado'), findsOneWidget);
        expect(find.text('+S/ 300.00'), findsOneWidget);
        expect(find.text('Reintentar'), findsNothing);
        expect(repository.watchCalls, 2);
      },
    );

    testWidgets(
      'muestra diálogo de eliminación, respeta Cancelar y elimina al confirmar',
      (tester) async {
        final repository = InMemoryWalletRepository(
          latency: Duration.zero,
          movements: <Movement>[
            Movement(
              id: 'tx-del-1',
              title: 'Pasajes al campus',
              category: 'Transporte',
              amount: 25,
              type: MovementType.expense,
              date: DateTime(2026, 11, 12),
            ),
            Movement(
              id: 'tx-del-2',
              title: 'Beca comedor',
              category: 'Beca',
              amount: 400,
              type: MovementType.income,
              date: DateTime(2026, 11, 10),
            ),
          ],
        );
        addTearDown(repository.dispose);

        WalletSummary? latestSummary;
        final subscription = repository.watchSummary().listen(
          (summary) => latestSummary = summary,
        );
        addTearDown(subscription.cancel);

        await pumpWalletApp(tester, repository: repository);

        expect(find.text('Pasajes al campus'), findsOneWidget);
        expect(find.text('Beca comedor'), findsOneWidget);

        // Abre el menú contextual y cancela la eliminación.
        await tester.tap(find.byTooltip('Acciones del movimiento').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Eliminar'));
        await tester.pumpAndSettle();

        expect(find.text('¿Eliminar movimiento?'), findsOneWidget);
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.text('Pasajes al campus'), findsOneWidget);

        // Vuelve a abrir el diálogo y confirma la eliminación.
        await tester.tap(find.byTooltip('Acciones del movimiento').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Eliminar'));
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
        await tester.pumpAndSettle();

        expect(find.text('Pasajes al campus'), findsNothing);
        expect(find.text('Beca comedor'), findsOneWidget);

        expect(latestSummary, isNotNull);
        expect(latestSummary!.movements.map((m) => m.id).toList(), <String>[
          'tx-del-2',
        ]);
      },
    );

    testWidgets(
      'muestra diálogo de vaciar historial, respeta Cancelar y vacía al confirmar',
      (tester) async {
        final repository = InMemoryWalletRepository(
          latency: Duration.zero,
          movements: <Movement>[
            Movement(
              id: 'tx-clr-1',
              title: 'Compra de libros',
              category: 'Educación',
              amount: 95,
              type: MovementType.expense,
              date: DateTime(2026, 11, 12),
            ),
            Movement(
              id: 'tx-clr-2',
              title: 'Trabajo de medio tiempo',
              category: 'Trabajo',
              amount: 600,
              type: MovementType.income,
              date: DateTime(2026, 11, 11),
            ),
          ],
        );
        addTearDown(repository.dispose);

        WalletSummary? latestSummary;
        final subscription = repository.watchSummary().listen(
          (summary) => latestSummary = summary,
        );
        addTearDown(subscription.cancel);

        await pumpWalletApp(tester, repository: repository);

        // Refresca desde la barra superior y mediante pull-to-refresh.
        await tester.tap(find.byTooltip('Actualizar'));
        await tester.pumpAndSettle();
        await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
        await tester.pumpAndSettle();

        // Abre diálogo de vaciado y cancela.
        await tester.tap(find.text('Vaciar'));
        await tester.pumpAndSettle();
        expect(find.text('¿Vaciar el historial?'), findsOneWidget);

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.text('Compra de libros'), findsOneWidget);

        // Confirma vaciar historial -> transiciona al estado vacío.
        await tester.tap(find.text('Vaciar'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Vaciar historial'));
        await tester.pumpAndSettle();

        expect(
          find.text('Aún no hay movimientos registrados.'),
          findsOneWidget,
        );
        expect(find.text('Compra de libros'), findsNothing);
        expect(find.text('Vaciar'), findsNothing);

        expect(latestSummary, isNotNull);
        expect(latestSummary!.movements, isEmpty);
      },
    );
  });
}

/// Repositorio doble que falla la primera suscripción y entrega datos válidos
/// al reintentar.
class _FlakyWalletRepository implements WalletRepository {
  _FlakyWalletRepository({required this.recoveredSummary});

  final WalletSummary recoveredSummary;
  int watchCalls = 0;

  @override
  Stream<WalletSummary> watchSummary() {
    watchCalls += 1;
    if (watchCalls == 1) {
      return Stream<WalletSummary>.error(Exception('fallo temporal'));
    }
    return Stream<WalletSummary>.value(recoveredSummary);
  }

  @override
  Future<void> addMovement(Movement movement) async {}

  @override
  Future<void> updateMovement(Movement movement) async {}

  @override
  Future<void> removeMovement(String movementId) async {}

  @override
  Future<void> clearMovements() async {}
}
