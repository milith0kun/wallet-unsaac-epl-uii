import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/app.dart';
import 'package:wallet_unsaac/app_dependencies.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:wallet_unsaac/features/wallet/data/repositories/in_memory_wallet_repository.dart';
import 'package:wallet_unsaac/features/weather/data/repositories/demo_weather_repository.dart';

void main() {
  testWidgets('permite iniciar sesión demo y ver la billetera', (tester) async {
    final dependencies = AppDependencies.demo(
      authRepository: DemoAuthRepository(latency: Duration.zero),
      walletRepository: InMemoryWalletRepository(latency: Duration.zero),
      weatherRepository: const DemoWeatherRepository(latency: Duration.zero),
    );

    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(WalletApp(dependencies: dependencies));
    await tester.pumpAndSettle();

    expect(find.text('Wallet UNSAAC'), findsWidgets);
    expect(find.text('Inicia sesión'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      DemoAuthRepository.demoEmail,
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      DemoAuthRepository.demoPassword,
    );
    await tester.pump();

    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Saldo disponible'), findsOneWidget);
    expect(find.text('Movimientos recientes'), findsOneWidget);
    expect(find.text('Sueldo de prácticas'), findsOneWidget);
  });
}
