import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_data.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_filter.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';

/// Cálculos del panel financiero.
///
/// Es una clase pura: no conoce Flutter, Firestore ni el bloc. Recibe la lista
/// de movimientos y un filtro, y devuelve un [DashboardData] listo para pintar.
/// Al ser pura se puede probar con casos límite sin levantar widgets.
abstract final class DashboardCalculator {
  /// Calcula los indicadores del panel.
  ///
  /// Reglas que debe cumplir la implementación completa:
  /// - aplicar [DashboardFilter.type] y el rango inclusivo [from]–[to] por día;
  /// - sumar ingresos y egresos del conjunto filtrado;
  /// - `expensesByCategory`: solo egresos, agrupados por categoría, ordenados
  ///   de mayor a menor monto (desempate alfabético);
  /// - `monthlyBalance`: suma de `signedAmount` agrupada por año-mes, ordenada
  ///   ascendentemente;
  /// - si no hay movimientos que cumplan el filtro, devolver
  ///   `DashboardData.empty()`;
  /// - si `from` es posterior a `to`, devolver vacío.
  ///
  /// TODO(hito4): implementar filtros, agrupación por categoría y serie
  /// mensual. La versión base solo calcula los totales sin filtrar y deja las
  /// listas vacías, por lo que las gráficas no tienen datos.
  static DashboardData calculate(
    List<Movement> movements, {
    DashboardFilter filter = const DashboardFilter(),
  }) {
    final income = movements
        .where((movement) => movement.isIncome)
        .fold<double>(0, (total, movement) => total + movement.amount);
    final expenses = movements
        .where((movement) => !movement.isIncome)
        .fold<double>(0, (total, movement) => total + movement.amount);
    return DashboardData(
      income: income,
      expenses: expenses,
      balance: income - expenses,
      count: movements.length,
      expensesByCategory: const <CategoryTotal>[],
      monthlyBalance: const <MonthlyBalance>[],
    );
  }
}
