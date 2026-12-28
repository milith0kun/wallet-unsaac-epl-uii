import 'package:equatable/equatable.dart';

/// Intenciones que la interfaz envía al [AuthBloc].
sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Solicita restaurar la sesión y escuchar cambios de autenticación.
final class AuthStarted extends AuthEvent {
  const AuthStarted();
}

/// Solicita iniciar sesión con correo y contraseña.
final class AuthSignInRequested extends AuthEvent {
  const AuthSignInRequested({required this.email, required this.password});

  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

/// Solicita crear una cuenta nueva.
final class AuthSignUpRequested extends AuthEvent {
  const AuthSignUpRequested({required this.email, required this.password});

  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

/// Solicita cerrar la sesión actual.
final class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}
