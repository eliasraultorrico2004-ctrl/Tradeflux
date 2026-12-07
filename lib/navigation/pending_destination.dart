import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Conserva únicamente rutas internas conocidas durante el acceso. No admite
/// direcciones externas, consultas arbitrarias ni enlaces de autenticación.
class PendingDestination {
  String? _path;
  static bool allowed(String path) =>
      const {
        '/publish',
        '/favorites',
        '/messages',
        '/profile/listings',
      }.contains(path) ||
      RegExp(r'^/(?:listings|conversations)/[a-fA-F0-9-]{36}(?:/edit)?$')
          .hasMatch(path);
  void remember(String? path) {
    if (path != null && allowed(path)) _path = path;
  }

  String? take() {
    final value = _path;
    _path = null;
    return value;
  }

  void clear() => _path = null;
}

/// No es un permiso ni una sesión: solo recuerda la pantalla que se estaba
/// consultando. Los guardas del router y RLS se aplican igualmente al volver.
final pendingDestinationProvider = Provider<PendingDestination>(
  (ref) => PendingDestination(),
);
