import 'package:equatable/equatable.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';

/// Filtros del panel financiero.
///
/// [type] restringe a ingresos o egresos; [from] y [to] son fechas inclusivas
/// por día. Si ambos son `null`, no se aplica filtro de periodo. Si `from` es
/// posterior a `to`, el resultado debe quedar vacío.
class DashboardFilter extends Equatable {
  const DashboardFilter({this.type, this.from, this.to});

  final MovementType? type;
  final DateTime? from;
  final DateTime? to;

  bool get hasDateFilter => from != null || to != null;

  @override
  List<Object?> get props => [type, from, to];
}
