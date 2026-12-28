import 'dart:async';

import 'package:wallet_unsaac/features/auth/domain/entities/app_user.dart';
import 'package:wallet_unsaac/features/auth/domain/errors/auth_exception.dart';
import 'package:wallet_unsaac/features/auth/domain/repositories/auth_repository.dart';

/// Adaptador de autenticación para el modo demo y las pruebas.
///
/// Mantiene usuarios en memoria. Los códigos de error imitan a Firebase Auth
/// para que [AuthErrorMapper] y [AuthBloc] se comporten igual que en
/// producción. Los datos se pierden al cerrar la aplicación.
class DemoAuthRepository implements AuthRepository {
  DemoAuthRepository({
    Duration latency = const Duration(milliseconds: 250),
    Map<String, String>? users,
  }) : latency = latency,
       _passwords = <String, String>{demoEmail: demoPassword, ...?users} {
    for (final email in _passwords.keys) {
      _profiles[email] = AppUser(
        uid: 'demo-${email.hashCode.abs()}',
        email: email,
      );
    }
  }

  /// Credenciales de demostración que se muestran en la pantalla de acceso.
  static const String demoEmail = 'demo@unsaac.edu.pe';
  static const String demoPassword = 'demo1234';

  final Duration latency;
  final Map<String, String> _passwords;
  final Map<String, AppUser> _profiles = <String, AppUser>{};
  final StreamController<AppUser?> _controller =
      StreamController<AppUser?>.broadcast();

  AppUser? _currentUser;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Stream<AppUser?> authStateChanges() {
    // Igual que el repositorio de la billetera: el estado vigente se encola al
    // escuchar y cada cambio posterior llega por el controlador broadcast.
    return Stream<AppUser?>.multi((controller) {
      controller.add(_currentUser);
      final subscription = _controller.stream.listen(
        controller.add,
        onError: controller.addError,
      );
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    await _simulateLatency();
    final normalized = _normalize(email);
    if (!_isValidEmail(normalized)) {
      throw const AuthException('invalid-email');
    }
    if (!_profiles.containsKey(normalized)) {
      throw const AuthException('user-not-found');
    }
    if (_passwords[normalized] != password) {
      throw const AuthException('wrong-password');
    }
    _currentUser = _profiles[normalized];
    _controller.add(_currentUser);
    return _currentUser!;
  }

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
  }) async {
    await _simulateLatency();
    final normalized = _normalize(email);
    if (!_isValidEmail(normalized)) {
      throw const AuthException('invalid-email');
    }
    if (_profiles.containsKey(normalized)) {
      throw const AuthException('email-already-in-use');
    }
    if (password.length < 6) {
      throw const AuthException('weak-password');
    }
    final user = AppUser(
      uid: 'demo-${normalized.hashCode.abs()}',
      email: normalized,
    );
    _profiles[normalized] = user;
    _passwords[normalized] = password;
    _currentUser = user;
    _controller.add(_currentUser);
    return user;
  }

  @override
  Future<void> signOut() async {
    await _simulateLatency();
    _currentUser = null;
    _controller.add(null);
  }

  Future<void> _simulateLatency() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
  }

  static String _normalize(String email) => email.trim().toLowerCase();

  static bool _isValidEmail(String email) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);

  /// Libera el controlador de eventos. Útil en pruebas que crean muchos
  /// repositorios.
  Future<void> dispose() => _controller.close();
}
