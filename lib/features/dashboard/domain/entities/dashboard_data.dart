import 'package:equatable/equatable.dart';
import 'package:wallet_unsaac/core/utils/date_format.dart';

/// Total de gastos consolidado por categoría.
class CategoryTotal extends Equatable {
  const CategoryTotal({required this.category, required this.amount});

  final String category;
  final double amount;

  @override
  List<Object?> get props => [category, amount];
}

/// Saldo neto de un mes (ingresos menos egresos).
class MonthlyBalance extends Equatable {
  const MonthlyBalance({
    required this.year,
    required this.month,
    required this.balance,
  });

  final int year;
  final int month;
  final double balance;

  /// Etiqueta corta para el eje de la gráfica: `nov 26`.
  String get label => formatMonthYear(year, month);

  @override
  List<Object?> get props => [year, month, balance];
}

/// Resultado del cálculo del panel para un conjunto de movimientos y filtros.
class DashboardData extends Equatable {
  const DashboardData({
    required this.income,
    required this.expenses,
    required this.balance,
    required this.count,
    required this.expensesByCategory,
    required this.monthlyBalance,
  });

  const DashboardData.empty()
    : income = 0,
      expenses = 0,
      balance = 0,
      count = 0,
      expensesByCategory = const <CategoryTotal>[],
      monthlyBalance = const <MonthlyBalance>[];

  final double income;
  final double expenses;
  final double balance;
  final int count;

  /// Gastos agrupados por categoría, de mayor a menor monto.
  final List<CategoryTotal> expensesByCategory;

  /// Saldo por mes, ordenado cronológicamente de forma ascendente.
  final List<MonthlyBalance> monthlyBalance;

  bool get isEmpty => count == 0;

  @override
  List<Object?> get props => [
    income,
    expenses,
    balance,
    count,
    expensesByCategory,
    monthlyBalance,
  ];
}
