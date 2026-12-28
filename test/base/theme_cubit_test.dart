import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/core/theme/theme_cubit.dart';

void main() {
  group('ThemeCubit', () {
    test('inicia en tema claro y alterna a oscuro', () {
      final cubit = ThemeCubit();
      addTearDown(cubit.close);

      expect(cubit.state, ThemeMode.light);
      cubit.toggle();
      expect(cubit.state, ThemeMode.dark);
      cubit.toggle();
      expect(cubit.state, ThemeMode.light);
    });

    test('permite fijar un modo explícito', () {
      final cubit = ThemeCubit();
      addTearDown(cubit.close);

      cubit.setMode(ThemeMode.dark);
      expect(cubit.state, ThemeMode.dark);
    });
  });
}
