import 'dart:async';

import 'package:flutter/foundation.dart';

/// Adapta un `Stream` a un `Listenable` para `GoRouter.refreshListenable`.
///
/// `GoRouter` vuelve a evaluar el `redirect` cada vez que este objeto notifica
/// un cambio. Al conectarlo al stream del [AuthBloc], cualquier inicio o cierre
/// de sesión dispara la redirección correspondiente.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    _subscription = stream.asBroadcastStream().listen(
      (_) => notifyListeners(),
    );
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
