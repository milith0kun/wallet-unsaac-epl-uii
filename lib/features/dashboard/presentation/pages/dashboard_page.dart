import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wallet_unsaac/core/utils/date_format.dart';
import 'package:wallet_unsaac/core/utils/money.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_data.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_filter.dart';
import 'package:wallet_unsaac/features/dashboard/domain/services/dashboard_calculator.dart';
import 'package:wallet_unsaac/features/dashboard/presentation/widgets/category_chart.dart';
import 'package:wallet_unsaac/features/dashboard/presentation/widgets/monthly_chart.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_bloc.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_event.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_state.dart';
import 'package:wallet_unsaac/features/weather/presentation/widgets/weather_card.dart';

/// Panel financiero con indicadores, filtros y gráficas.
///
/// La página no calcula totales: delega en [DashboardCalculator] y solo
/// presenta el resultado. Los filtros viven en el estado local de la pantalla
/// porque son una decisión de visualización, no del dominio persistente.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  MovementType? _type;
  DateTimeRange? _range;

  DashboardFilter get _filter => DashboardFilter(
    type: _type,
    from: _range?.start,
    to: _range?.end,
  );

  bool get _hasFilters => _type != null || _range != null;

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final first = DateTime(now.year - 2, 1, 1);
    final last = DateTime(now.year + 1, 12, 31);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDateRange: _range,
      helpText: 'Filtra por periodo',
      saveText: 'Aplicar',
    );
    if (picked == null || !mounted) return;
    setState(() => _range = picked);
  }

  void _clearFilters() {
    setState(() {
      _type = null;
      _range = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel financiero'),
        actions: [
          IconButton(
            tooltip: 'Actualizar movimientos',
            onPressed: () => context.read<MovementsBloc>().add(
              const MovementsStarted(),
            ),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: BlocBuilder<MovementsBloc, MovementsState>(
        builder: (context, state) {
          return switch (state) {
            MovementsInitial() || MovementsLoading() => const Center(
              child: CircularProgressIndicator(),
            ),
            MovementsFailure(:final message) => _DashboardError(
              message: message,
            ),
            MovementsReady(:final summary) => _DashboardContent(
              data: DashboardCalculator.calculate(
                summary.movements,
                filter: _filter,
              ),
              type: _type,
              range: _range,
              hasFilters: _hasFilters,
              onTypeChanged: (type) => setState(() => _type = type),
              onPickRange: _pickRange,
              onClearRange: () => setState(() => _range = null),
              onClearFilters: _clearFilters,
            ),
          };
        },
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.data,
    required this.type,
    required this.range,
    required this.hasFilters,
    required this.onTypeChanged,
    required this.onPickRange,
    required this.onClearRange,
    required this.onClearFilters,
  });

  final DashboardData data;
  final MovementType? type;
  final DateTimeRange? range;
  final bool hasFilters;
  final ValueChanged<MovementType?> onTypeChanged;
  final VoidCallback onPickRange;
  final VoidCallback onClearRange;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Text(
          'Tu dinero, en perspectiva',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Filtra por tipo y periodo para leer tus finanzas.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Todos'),
              selected: type == null,
              onSelected: (_) => onTypeChanged(null),
            ),
            ChoiceChip(
              label: const Text('Ingresos'),
              selected: type == MovementType.income,
              onSelected: (_) => onTypeChanged(MovementType.income),
            ),
            ChoiceChip(
              label: const Text('Egresos'),
              selected: type == MovementType.expense,
              onSelected: (_) => onTypeChanged(MovementType.expense),
            ),
            OutlinedButton.icon(
              onPressed: onPickRange,
              icon: const Icon(Icons.date_range_outlined, size: 18),
              label: Text(
                range == null
                    ? 'Periodo'
                    : formatDateRange(range!.start, range!.end),
              ),
            ),
            if (range != null)
              TextButton(
                onPressed: onClearRange,
                child: const Text('Quitar periodo'),
              ),
            if (hasFilters)
              TextButton(
                onPressed: onClearFilters,
                child: const Text('Limpiar filtros'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        const WeatherCard(),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Ingresos',
                value: MoneyFormat.soles(data.income),
                icon: Icons.south_west,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: 'Egresos',
                value: MoneyFormat.soles(data.expenses),
                icon: Icons.north_east,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Balance',
                value: MoneyFormat.soles(data.balance),
                icon: Icons.account_balance_wallet_outlined,
                emphasized: true,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: 'Movimientos',
                value: data.count.toString(),
                icon: Icons.receipt_long_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (data.isEmpty)
          const _EmptyState()
        else ...[
          _ChartCard(
            title: 'Gastos por categoría',
            subtitle: '¿En qué se va tu dinero?',
            child: CategoryChart(data: data.expensesByCategory),
          ),
          const SizedBox(height: 14),
          _ChartCard(
            title: 'Saldo por mes',
            subtitle: 'Ingresos menos egresos de cada mes',
            child: MonthlyChart(data: data.monthlyBalance),
          ),
        ],
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: emphasized ? scheme.primaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: scheme.primary),
            const SizedBox(height: 10),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.insights_outlined,
              size: 40,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 10),
            Text(
              'Aún no hay movimientos para el filtro seleccionado.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Registra un ingreso o un egreso o cambia los filtros.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 40,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => context.read<MovementsBloc>().add(
                const MovementsStarted(),
              ),
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
