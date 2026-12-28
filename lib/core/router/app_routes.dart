/// Rutas nombradas de Wallet UNSAAC.
///
/// Se centralizan para que el enrutador, los guardias y las pantallas usen
/// exactamente los mismos paths. Las rutas públicas son [login] y [register];
/// el resto exige una sesión autenticada.
abstract final class AppRoutes {
  static const String login = '/login';
  static const String register = '/register';
  static const String wallet = '/wallet';
  static const String dashboard = '/dashboard';
  static const String profile = '/profile';
  static const String movementNew = '/movement/new';
  static const String movementPattern = '/movement/:id';

  /// Construye la ruta de edición de un movimiento concreto.
  static String movement(String id) => '/movement/$id';

  static const Set<String> publicRoutes = <String>{login, register};

  static bool isPublic(String location) => publicRoutes.contains(location);
}
