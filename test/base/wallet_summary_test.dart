import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/wallet_summary.dart';

import '../support/test_data.dart';

void main() {
  group('WalletSummary', () {
    test('calcula ingresos, egresos y saldo del conjunto', () {
      final summary = WalletSummary(movements: sampleMovements);

      expect(summary.income, 1500);
      expect(summary.expenses, 500);
      expect(summary.balance, 1000);
      expect(summary.isEmpty, isFalse);
    });

    test('un resumen vacío tiene totales en cero', () {
      const summary = WalletSummary(movements: []);

      expect(summary.income, 0);
      expect(summary.expenses, 0);
      expect(summary.balance, 0);
      expect(summary.isEmpty, isTrue);
    });
  });
}
