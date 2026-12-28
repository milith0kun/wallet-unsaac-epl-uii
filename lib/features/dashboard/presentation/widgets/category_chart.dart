import 'package:flutter/material.dart';
import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_data.dart';

/// Gráfica circular de gastos por categoría.
///
/// Debe usar `PieChart` de `fl_chart` con `Key('category-chart')`. Si [data]
/// está vacía, mostrar el texto «Sin gastos para el filtro seleccionado.».
///
/// TODO(hito4): implementar la gráfica y su estado vacío.
class CategoryChart extends StatelessWidget {
  const CategoryChart({super.key, required this.data});

  final List<CategoryTotal> data;

  @override
  Widget build(BuildContext context) {
    // TODO(hito4): reemplazar el marcador por un PieChart con secciones por
    // categoría, leyenda y porcentajes. La gráfica debe ocupar una altura
    // razonable (200–240 px) y no desbordar en pantallas pequeñas.
    return const SizedBox(
      height: 220,
      child: Center(
        child: Text('Gráfica por categoría pendiente (Hito 4).'),
      ),
    );
  }
}
