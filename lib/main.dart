import 'package:flutter/material.dart';
import 'package:wallet_unsaac/app.dart';
import 'package:wallet_unsaac/app_dependencies.dart';

/// Punto de entrada de Wallet UNSAAC.
///
/// Orden obligatorio:
/// 1. `WidgetsFlutterBinding.ensureInitialized()` habilita los canales de
///    plataforma antes de tocar servicios nativos.
/// 2. `AppDependencies.bootstrap()` decide el modo de ejecución. En modo demo
///    no se inicializa Firebase; en modo Firebase exige configuración real.
/// 3. `runApp` construye el árbol de widgets con las dependencias inyectadas.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dependencies = await AppDependencies.bootstrap();
  runApp(WalletApp(dependencies: dependencies));
}
