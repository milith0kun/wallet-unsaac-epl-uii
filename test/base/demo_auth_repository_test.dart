import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_unsaac/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:wallet_unsaac/features/auth/domain/errors/auth_exception.dart';

void main() {
  group('DemoAuthRepository', () {
    late DemoAuthRepository repository;

    setUp(() {
      repository = DemoAuthRepository(latency: Duration.zero);
    });

    tearDown(() => repository.dispose());

    test('inicia sesión con las credenciales demo', () async {
      final user = await repository.signIn(
        email: DemoAuthRepository.demoEmail,
        password: DemoAuthRepository.demoPassword,
      );

      expect(user.email, DemoAuthRepository.demoEmail);
      expect(repository.currentUser, user);
    });

    test('rechaza contraseña incorrecta con código wrong-password', () async {
      await expectLater(
        repository.signIn(
          email: DemoAuthRepository.demoEmail,
          password: 'incorrecta',
        ),
        throwsA(
          isA<AuthException>().having(
            (error) => error.code,
            'code',
            'wrong-password',
          ),
        ),
      );
    });

    test('registra un usuario nuevo y evita duplicados', () async {
      final user = await repository.signUp(
        email: 'nuevo@unsaac.edu.pe',
        password: 'secreta123',
      );
      expect(user.email, 'nuevo@unsaac.edu.pe');

      await expectLater(
        repository.signUp(
          email: 'nuevo@unsaac.edu.pe',
          password: 'secreta123',
        ),
        throwsA(
          isA<AuthException>().having(
            (error) => error.code,
            'code',
            'email-already-in-use',
          ),
        ),
      );
    });

    test('cierra sesión y notifica null por el stream', () async {
      await repository.signIn(
        email: DemoAuthRepository.demoEmail,
        password: DemoAuthRepository.demoPassword,
      );
      final next = repository.authStateChanges().skip(1).first;

      await repository.signOut();

      expect(await next, isNull);
      expect(repository.currentUser, isNull);
    });
  });
}
