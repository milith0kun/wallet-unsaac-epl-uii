import 'package:equatable/equatable.dart';
import 'package:wallet_unsaac/features/auth/domain/entities/app_user.dart';

/// Estados que puede emitir el [AuthBloc].
///
/// La jerarquía es sellada: en un instante la aplicación está en una sola
/// situación (inicial, cargando, autenticada, no autenticada o con error).
sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => const <Object?>[];
}

/// La aplicación aún no ha iniciado la restauración de sesión.
final class AuthInitial extends AuthState {
  const AuthInitial();
}

/// Hay una operación de autenticación o restauración en curso.
final class AuthLoading extends AuthState {
  const AuthLoading();
}

/// Existe una sesión activa.
final class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.user);

  final AppUser user;

  @override
  List<Object?> get props => [user];
}

/// No hay sesión activa.
final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

/// La última operación falló; [message] es apto para mostrarse al usuario.
final class AuthFailure extends AuthState {
  const AuthFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
