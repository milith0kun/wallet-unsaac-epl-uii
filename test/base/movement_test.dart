import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';

void main() {
  group('Movement', () {
    test('deriva el signo del tipo y conserva el monto positivo', () {
      final income = Movement(
        id: 'tx-1',
        title: 'Sueldo',
        category: 'Trabajo',
        amount: 1000,
        type: MovementType.income,
        date: _fixedDate,
      );
      final expense = Movement(
        id: 'tx-2',
        title: 'Pasajes',
        category: 'Transporte',
        amount: 50,
        type: MovementType.expense,
        date: _fixedDate,
      );

      expect(income.isIncome, isTrue);
      expect(income.signedAmount, 1000);
      expect(expense.isIncome, isFalse);
      expect(expense.signedAmount, -50);
    });

    test('copyWith cambia solo los campos indicados', () {
      final original = Movement(
        id: 'tx-1',
        title: 'Sueldo',
        category: 'Trabajo',
        amount: 1000,
        type: MovementType.income,
        date: DateTime(2026, 11, 2),
      );

      final edited = original.copyWith(title: 'Sueldo de prácticas');

      expect(edited.id, original.id);
      expect(edited.title, 'Sueldo de prácticas');
      expect(edited.amount, original.amount);
      expect(edited.type, original.type);
      expect(edited.date, original.date);
    });

    test('compara por valor con Equatable', () {
      final a = Movement(
        id: 'tx-1',
        title: 'Sueldo',
        category: 'Trabajo',
        amount: 1000,
        type: MovementType.income,
        date: DateTime(2026, 11, 2),
      );
      final b = Movement(
        id: 'tx-1',
        title: 'Sueldo',
        category: 'Trabajo',
        amount: 1000,
        type: MovementType.income,
        date: DateTime(2026, 11, 2),
      );
      final c = a.copyWith(amount: 999);

      expect(a, b);
      expect(a, isNot(c));
    });
  });
}

final DateTime _fixedDate = DateTime(2026, 11, 2);
