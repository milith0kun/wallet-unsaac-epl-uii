import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/core/utils/date_format.dart';
import 'package:wallet_unsaac/core/utils/money.dart';

void main() {
  group('MoneyFormat', () {
    test('formatea montos positivos con separador de miles', () {
      expect(MoneyFormat.soles(1274.6), 'S/ 1,274.60');
      expect(MoneyFormat.soles(7.5), 'S/ 7.50');
    });

    test('formatea montos negativos y cero', () {
      expect(MoneyFormat.soles(-50), '-S/ 50.00');
      expect(MoneyFormat.soles(0), 'S/ 0.00');
    });

    test('formatea fechas cortas', () {
      expect(formatShortDate(DateTime(2026, 11, 2)), '02/11/2026');
    });
  });

  group('date_format', () {
    test('abrevia meses en español', () {
      expect(monthAbbreviation(1), 'ene');
      expect(monthAbbreviation(11), 'nov');
      expect(monthAbbreviation(13), '');
    });

    test('construye etiquetas de mes y año', () {
      expect(formatMonthYear(2026, 11), 'nov 26');
      expect(formatMonthYear(2027, 1), 'ene 27');
    });
  });
}
