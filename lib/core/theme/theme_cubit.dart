import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Estado global del tema claro/oscuro.
///
/// Es un `Cubit` porque no necesita eventos explícitos: solo alterna o fija un
/// modo. Vive por encima del `MaterialApp` para que cualquier pantalla pueda
/// leerlo y cambiarlo.
class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit({ThemeMode initialMode = ThemeMode.light}) : super(initialMode);

  void toggle() {
    emit(
      state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  void setMode(ThemeMode mode) => emit(mode);
}
