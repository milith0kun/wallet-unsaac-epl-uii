import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:wallet_unsaac/core/utils/money.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_data.dart';

/// Gráfica de barras del saldo mensual.
///
/// Usa `BarChart` de `fl_chart` con `ValueKey('monthly-chart')`. Si [data] está
/// vacía, muestra «Sin movimientos para el periodo seleccionado.».
class MonthlyChart extends StatelessWidget {
  const MonthlyChart({super.key, required this.data});

  final List<MonthlyBalance> data;

  static const double _leftReservedSize = 44;
  static const double _bottomReservedSize = 28;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (data.isEmpty) {
      return SizedBox(
        height: 180,
        child: Center(
          child: Text(
            'Sin movimientos para el periodo seleccionado.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final scheme = theme.colorScheme;
    final positiveColor = theme.brightness == Brightness.dark
        ? const Color(0xFF52B788)
        : const Color(0xFF2D6A4F);
    final negativeColor = scheme.error;
    final axisStyle = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontSize: 10,
    );

    final (minY, maxY) = _computeYBounds(data);

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 280.0;
        final plotWidth = math.max(
          120.0,
          availableWidth - _leftReservedSize - 12,
        );
        final slotWidth = plotWidth / data.length;
        final barWidth = (slotWidth * 0.48).clamp(3.0, 24.0);
        final cornerRadius = Radius.circular(math.min(6.0, barWidth / 2));

        const minLabelSlotWidth = 46.0;
        final maxVisibleLabels = math.max(
          1,
          (plotWidth / minLabelSlotWidth).floor(),
        );
        final labelStep = (data.length / maxVisibleLabels).ceil().clamp(
          1,
          data.length,
        );

        final groups = List<BarChartGroupData>.generate(data.length, (index) {
          final item = data[index];
          final isNegative = item.balance < 0;
          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                fromY: 0,
                toY: item.balance,
                width: barWidth,
                color: isNegative ? negativeColor : positiveColor,
                borderRadius: isNegative
                    ? BorderRadius.vertical(bottom: cornerRadius)
                    : BorderRadius.vertical(top: cornerRadius),
              ),
            ],
          );
        });

        final chart = Padding(
          padding: const EdgeInsets.only(top: 12, right: 12, bottom: 4),
          child: BarChart(
            key: const ValueKey('monthly-chart'),
            BarChartData(
              minY: minY,
              maxY: maxY,
              baselineY: 0,
              alignment: BarChartAlignment.spaceAround,
              barGroups: groups,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) => FlLine(
                  color: scheme.outlineVariant.withValues(alpha: 0.45),
                  strokeWidth: 1,
                ),
              ),
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(y: 0, color: scheme.outline, strokeWidth: 1.2),
                ],
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => scheme.inverseSurface,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    if (groupIndex < 0 || groupIndex >= data.length) {
                      return null;
                    }
                    final item = data[groupIndex];
                    return BarTooltipItem(
                      '${item.label}\n${MoneyFormat.soles(item.balance)}',
                      TextStyle(
                        color: scheme.onInverseSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: _leftReservedSize,
                    minIncluded: minY == 0,
                    maxIncluded: maxY == 0,
                    getTitlesWidget: (value, meta) {
                      return SideTitleWidget(
                        meta: meta,
                        space: 6,
                        child: Text(
                          _formatAxisValue(value, meta.appliedInterval),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.clip,
                          style: axisStyle,
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: _bottomReservedSize,
                    getTitlesWidget: (value, meta) {
                      final index = value.round();
                      if (index < 0 || index >= data.length) {
                        return const SizedBox.shrink();
                      }
                      if (index % labelStep != 0) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        meta: meta,
                        space: 6,
                        child: Text(
                          data[index].label,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.fade,
                          style: axisStyle,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        if (constraints.hasBoundedHeight) {
          return chart;
        }
        return SizedBox(height: 220, child: chart);
      },
    );
  }

  static (double, double) _computeYBounds(List<MonthlyBalance> items) {
    var rawMin = items.first.balance;
    var rawMax = items.first.balance;
    for (final item in items) {
      if (item.balance < rawMin) rawMin = item.balance;
      if (item.balance > rawMax) rawMax = item.balance;
    }

    final baseMin = math.min(0.0, rawMin);
    final baseMax = math.max(0.0, rawMax);
    final span = baseMax - baseMin;

    if (!span.isFinite || span <= 0) {
      return (-10.0, 10.0);
    }

    final margin = span * 0.18;
    final minY = baseMin < 0 ? baseMin - margin : 0.0;
    final maxY = baseMax > 0 ? baseMax + margin : 0.0;
    return (minY, maxY);
  }

  static String _formatAxisValue(double value, double appliedInterval) {
    if (value.abs() < 0.005) return '0';
    if (value.abs() >= 1000) {
      final thousands = value / 1000;
      if ((thousands - thousands.roundToDouble()).abs() < 0.05) {
        return '${thousands.round()}k';
      }
      return '${thousands.toStringAsFixed(1)}k';
    }
    final hasFraction = (value - value.roundToDouble()).abs() >= 0.05;
    if (appliedInterval < 0.1) {
      return value.toStringAsFixed(2);
    }
    if (appliedInterval < 1 || (value.abs() < 5 && hasFraction)) {
      return value.toStringAsFixed(1);
    }
    return value.round().toString();
  }
}
