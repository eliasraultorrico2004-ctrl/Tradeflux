/// Identidad mínima para la interfaz. Los tokens y contraseñas quedan en el SDK;
/// no se copian al estado del marketplace ni se utilizan perfiles como permisos.
class AccountSession {
  const AccountSession({
    required this.userId,
    required this.email,
    this.recoveringPassword = false,
  });
  final String userId;
  final String email;
  final bool recoveringPassword;
}

/// Datos privados del titular en esta fase. La futura ficha pública del vendedor
/// tendrá sus propias reglas; el correo nunca se guarda en la tabla de perfiles.
class AccountProfile {
  const AccountProfile({required this.name, required this.city});
  final String name;
  final String city;
}

/// Error apto para mostrar al usuario, sin SQL, tokens ni mensajes internos.
class AccountFailure implements Exception {
  const AccountFailure(this.message);
  final String message;
}

/// Contrato de cuentas reales. La implementación de pruebas se inyecta desde
/// fuera de la app; nunca se simula un acceso exitoso si falta el servidor.
abstract class AccountRepository {
  /// Indica que existe una configuración de cuentas, no que haya conexión.
  bool get available;

  /// Instantánea local del SDK; el servidor valida el token en cada operación.
  AccountSession? get currentSession;

  /// Cambios de identidad, cierre y recuperación. El consumidor debe atender
  /// los errores de red del stream para evitar excepciones sin manejar.
  Stream<AccountSession?> get sessions;

  /// Conserva exactamente la contraseña e inicia sesión con el correo recortado.
  Future<void> signIn(String email, String password);

  /// Devuelve true si hace falta confirmar el correo. Crear un usuario sin
  /// recibir una sesión no concede acceso a las pantallas privadas.
  Future<bool> signUp(String email, String password);

  /// Solicita el correo de recuperación. La interfaz da la misma respuesta
  /// positiva exista o no una cuenta asociada, para proteger su privacidad.
  Future<void> requestPasswordReset(String email);

  /// Requiere una sesión válida. Solo un guardado exitoso abandona el modo de
  /// recuperación; un error permite corregir y volver a intentar.
  Future<void> updatePassword(String password);

  /// Cierra únicamente este dispositivo; no revoca las demás sesiones del titular.
  Future<void> signOut();

  /// Solo consulta y modifica el perfil de la sesión actual. El servidor vuelve
  /// a comprobar esa propiedad mediante RLS aunque alguien altere el cliente.
  Future<AccountProfile> loadProfile();

  /// Guarda nombre y ciudad validados, sin permitir elegir otro propietario.
  Future<void> saveProfile(AccountProfile profile);
}

/// Conserva el prototipo navegable mientras se configura el servicio. Todos los
/// intentos de cuenta fallan explícitamente: no existe un acceso de demostración.
class UnavailableAccountRepository implements AccountRepository {
  const UnavailableAccountRepository();
  @override
  bool get available => false;
  @override
  AccountSession? get currentSession => null;
  @override
  Stream<AccountSession?> get sessions => const Stream.empty();

  Never _unavailable() => throw const AccountFailure(
    'Las cuentas todavía no están disponibles. Podés seguir explorando la demostración.',
  );
  @override
  Future<void> signIn(String email, String password) async => _unavailable();
  @override
  Future<bool> signUp(String email, String password) async => _unavailable();
  @override
  Future<void> requestPasswordReset(String email) async => _unavailable();
  @override
  Future<void> updatePassword(String password) async => _unavailable();
  @override
  Future<void> signOut() async => _unavailable();
  @override
  Future<AccountProfile> loadProfile() async => _unavailable();
  @override
  Future<void> saveProfile(AccountProfile profile) async => _unavailable();
}

/// Las mismas restricciones se aplican en el formulario y antes de consultar el
/// servidor. No se recorta la contraseña: los espacios pueden ser intencionales.
String? validateAccountEmail(String? value) {
  final email = value?.trim() ?? '';
  return email.length <= 254 &&
          RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
      ? null
      : 'Escribí un correo válido.';
}

String? validateNewPassword(String? value) =>
    (value?.length ?? 0) >= 8 ? null : 'Usá al menos 8 caracteres.';

String? validateProfileText(String? value) {
  final length = value?.trim().length ?? 0;
  return length >= 2 && length <= 60
      ? null
      : 'Escribí entre 2 y 60 caracteres.';
}
