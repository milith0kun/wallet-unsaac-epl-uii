import 'package:wallet_unsaac/core/utils/date_format.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_data.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_filter.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';

/// Cálculos del panel financiero.
///
/// Es una clase pura: no conoce Flutter, Firestore ni el bloc. Recibe la lista
/// de movimientos y un filtro, y devuelve un [DashboardData] listo para pintar.
/// Al ser pura se puede probar con casos límite sin levantar widgets.
abstract final class DashboardCalculator {
  /// Calcula los indicadores del panel aplicando [filter].
  ///
  /// - Aplica [DashboardFilter.type] y el rango inclusivo [from]–[to] por día.
  /// - Si `from` es posterior a `to` o ningún movimiento cumple el filtro,
  ///   devuelve [DashboardData.empty].
  /// - `expensesByCategory` agrupa solo egresos por categoría, ordenados por
  ///   monto descendente con desempate alfabético ascendente.
  /// - `monthlyBalance` agrupa todos los movimientos filtrados por año y mes
  ///   sumando `signedAmount`, ordenados cronológicamente de forma ascendente.
  static DashboardData calculate(
    List<Movement> movements, {
    DashboardFilter filter = const DashboardFilter(),
  }) {
    final fromDay = filter.from != null ? dateOnly(filter.from!) : null;
    final toDay = filter.to != null ? dateOnly(filter.to!) : null;

    if (fromDay != null && toDay != null && fromDay.isAfter(toDay)) {
      return const DashboardData.empty();
    }

    final hasDateBounds = fromDay != null || toDay != null;
    final filtered = <Movement>[];
    for (final movement in movements) {
      if (filter.type != null && movement.type != filter.type) {
        continue;
      }
      if (hasDateBounds) {
        final day = dateOnly(movement.date);
        if (fromDay != null && day.isBefore(fromDay)) {
          continue;
        }
        if (toDay != null && day.isAfter(toDay)) {
          continue;
        }
      }
      filtered.add(movement);
    }

    if (filtered.isEmpty) {
      return const DashboardData.empty();
    }

    var income = 0.0;
    var expenses = 0.0;
    final categoryTotals = <String, double>{};
    final monthlyTotals = <(int, int), double>{};

    for (final movement in filtered) {
      if (movement.isIncome) {
        income += movement.amount;
      } else {
        expenses += movement.amount;
        categoryTotals.update(
          movement.category,
          (value) => value + movement.amount,
          ifAbsent: () => movement.amount,
        );
      }

      final monthKey = (movement.date.year, movement.date.month);
      monthlyTotals.update(
        monthKey,
        (value) => value + movement.signedAmount,
        ifAbsent: () => movement.signedAmount,
      );
    }

    final expensesByCategory =
        categoryTotals.entries
            .map(
              (entry) =>
                  CategoryTotal(category: entry.key, amount: entry.value),
            )
            .toList()
          ..sort((a, b) {
            final amountOrder = b.amount.compareTo(a.amount);
            if (amountOrder != 0) return amountOrder;
            return a.category.compareTo(b.category);
          });

    final monthlyBalance =
        monthlyTotals.entries
            .map(
              (entry) => MonthlyBalance(
                year: entry.key.$1,
                month: entry.key.$2,
                balance: entry.value,
              ),
            )
            .toList()
          ..sort((a, b) {
            final yearOrder = a.year.compareTo(b.year);
            if (yearOrder != 0) return yearOrder;
            return a.month.compareTo(b.month);
          });

    return DashboardData(
      income: income,
      expenses: expenses,
      balance: income - expenses,
      count: filtered.length,
      expensesByCategory: List<CategoryTotal>.unmodifiable(expensesByCategory),
      monthlyBalance: List<MonthlyBalance>.unmodifiable(monthlyBalance),
    );
  }
}
