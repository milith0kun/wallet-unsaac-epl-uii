import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:wallet_unsaac/core/utils/money.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_data.dart';

/// Gráfica circular de gastos por categoría.
///
/// Usa `PieChart` de `fl_chart` con `ValueKey('category-chart')` y una leyenda
/// adaptable. Si [data] está vacía, muestra «Sin gastos para el filtro
/// seleccionado.».
class CategoryChart extends StatelessWidget {
  const CategoryChart({super.key, required this.data});

  final List<CategoryTotal> data;

  static const List<Color> _palette = <Color>[
    Color(0xFF7A1F2B),
    Color(0xFF1E5F74),
    Color(0xFF2E6F40),
    Color(0xFFA85A19),
    Color(0xFF5B3758),
    Color(0xFF3D5A80),
    Color(0xFF9E3B33),
    Color(0xFF4A5568),
  ];

  static Color _colorForIndex(int index) => _palette[index % _palette.length];

  static double _positiveAmount(double amount) => amount > 0 ? amount : 0.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (data.isEmpty) {
      return SizedBox(
        height: 180,
        child: Center(
          child: Text(
            'Sin gastos para el filtro seleccionado.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final total = data.fold<double>(
      0,
      (sum, item) => sum + _positiveAmount(item.amount),
    );
    final entries = List.generate(data.length, (i) {
      final item = data[i];
      final amount = _positiveAmount(item.amount);
      final percent = total > 0 ? (amount / total) * 100 : 0.0;
      return (
        category: item.category,
        amount: amount,
        percent: percent,
        percentLabel: '${percent.round()}%',
        color: _colorForIndex(i),
      );
    });

    return LayoutBuilder(
      builder: (context, constraints) {
        final hasBoundedHeight = constraints.hasBoundedHeight;
        final availableWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 280.0;
        final maxPieHeight = hasBoundedHeight
            ? math.max(0.0, constraints.maxHeight - 24.0)
            : 200.0;
        final pieHeight = hasBoundedHeight
            ? math.min(
                maxPieHeight,
                (constraints.maxHeight * 0.56).clamp(0.0, 190.0),
              )
            : 200.0;
        final diameter = math.max(
          0.0,
          math.min(pieHeight, availableWidth) - 8.0,
        );
        final centerSpaceRadius = diameter * 0.22;
        final sectionRadius = diameter * 0.26;

        final sections = entries.map((entry) {
          final showSliceTitle = entry.percent >= 8;
          return PieChartSectionData(
            value: entry.amount,
            color: entry.color,
            radius: sectionRadius,
            showTitle: showSliceTitle,
            title: showSliceTitle ? entry.percentLabel : '',
            titleStyle: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          );
        }).toList();

        final chart = SizedBox(
          height: pieHeight,
          child: PieChart(
            key: const ValueKey('category-chart'),
            PieChartData(
              sections: sections,
              sectionsSpace: 2,
              centerSpaceRadius: centerSpaceRadius,
              startDegreeOffset: -90,
              borderData: FlBorderData(show: false),
            ),
          ),
        );

        final legend = Wrap(
          spacing: 12,
          runSpacing: 8,
          children: entries
              .map(
                (entry) => _LegendItem(
                  color: entry.color,
                  category: entry.category,
                  amountLabel: MoneyFormat.soles(entry.amount),
                  percentLabel: entry.percentLabel,
                ),
              )
              .toList(),
        );

        if (hasBoundedHeight) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              chart,
              const SizedBox(height: 12),
              Expanded(child: SingleChildScrollView(child: legend)),
            ],
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [chart, const SizedBox(height: 12), legend],
        );
      },
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.category,
    required this.amountLabel,
    required this.percentLabel,
  });

  final Color color;
  final String category;
  final String amountLabel;
  final String percentLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.bodySmall;
    final valueStyle = labelStyle?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            category,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labelStyle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '· $amountLabel ($percentLabel)',
          maxLines: 1,
          softWrap: false,
          style: valueStyle,
        ),
      ],
    );
  }
}
