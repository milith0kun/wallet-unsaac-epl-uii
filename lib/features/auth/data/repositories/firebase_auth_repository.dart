import 'package:firebase_auth/firebase_auth.dart';
import 'package:wallet_unsaac/features/auth/domain/entities/app_user.dart';
import 'package:wallet_unsaac/features/auth/domain/repositories/auth_repository.dart';

/// Adaptador de autenticación con Firebase Authentication.
///
/// No traduce ni oculta errores: deja que [FirebaseAuthException] llegue al
/// bloc, que lo convierte en un mensaje con [AuthErrorMapper]. Los métodos de
/// escritura devuelven la entidad de dominio [AppUser], nunca el `User` de
/// Firebase.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  AppUser? get currentUser => _toDomain(_auth.currentUser);

  @override
  Stream<AppUser?> authStateChanges() =>
      _auth.authStateChanges().map(_toDomain);

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _requireUser(credential.user);
  }

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _requireUser(credential.user);
  }

  @override
  Future<void> signOut() => _auth.signOut();

  static AppUser? _toDomain(User? user) {
    if (user == null) return null;
    return AppUser(uid: user.uid, email: user.email ?? '');
  }

  static AppUser _requireUser(User? user) {
    final mapped = _toDomain(user);
    if (mapped == null) {
      throw StateError('Firebase no devolvió un usuario autenticado.');
    }
    return mapped;
  }
}
