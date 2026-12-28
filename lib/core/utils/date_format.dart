/// Utilidades de fecha para la interfaz y las gráficas.
///
/// Se evita `intl` para no sumar una dependencia innecesaria al proyecto. El
/// vocabulario es el español de Perú.
const List<String> _monthAbbreviations = <String>[
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// Abreviatura de tres letras del mes (1 = enero).
String monthAbbreviation(int month) {
  if (month < 1 || month > 12) return '';
  return _monthAbbreviations[month - 1];
}

/// Etiqueta corta de un mes y año: `nov 26`.
String formatMonthYear(int year, int month) {
  final shortYear = (year % 100).toString().padLeft(2, '0');
  return '${monthAbbreviation(month)} $shortYear';
}

/// Normaliza una fecha a medianoche local para comparar por día.
DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

/// Rango legible para los filtros del panel: `01/11/2026 – 30/11/2026`.
String formatDateRange(DateTime start, DateTime end) {
  String short(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$day/$month/${d.year}';
  }

  return '${short(start)} – ${short(end)}';
}
