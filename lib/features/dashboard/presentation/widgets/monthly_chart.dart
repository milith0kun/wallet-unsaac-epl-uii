import 'package:flutter/material.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_data.dart';

/// Gráfica de barras del saldo mensual.
///
/// Debe usar `BarChart` de `fl_chart` con `Key('monthly-chart')`. Si [data]
/// está vacía, mostrar el texto «Sin movimientos para el periodo seleccionado.».
///
/// TODO(hito4): implementar la gráfica y su estado vacío.
class MonthlyChart extends StatelessWidget {
  const MonthlyChart({super.key, required this.data});

  final List<MonthlyBalance> data;

  @override
  Widget build(BuildContext context) {
    // TODO(hito4): reemplazar el marcador por un BarChart con una barra por
    // mes. Los valores negativos deben verse por debajo del eje cero. Usa
    // etiquetas cortas (`nov 26`) y no permitas que los rótulos se solapen.
    return const SizedBox(
      height: 220,
      child: Center(
        child: Text('Gráfica mensual pendiente (Hito 4).'),
      ),
    );
  }
}
