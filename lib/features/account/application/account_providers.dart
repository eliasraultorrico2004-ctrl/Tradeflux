import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/account_repository.dart';

/// El punto de entrada reemplaza este proveedor solo cuando existe una
/// configuración válida. Las pruebas inyectan su repositorio independiente.
final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => const UnavailableAccountRepository(),
);

/// Una sola suscripción mantiene la sesión sin reconstruir todo el router.
/// Se atienden también errores del stream (por ejemplo, renovación sin red).
final accountSessionProvider =
    NotifierProvider<AccountSessionController, AccountSession?>(
      AccountSessionController.new,
    );

/// Refleja únicamente sesiones emitidas por el repositorio y cancela su escucha
/// al destruir el ámbito. El perfil de ejemplo nunca puede crear una sesión.
class AccountSessionController extends Notifier<AccountSession?> {
  @override
  AccountSession? build() {
    final repository = ref.watch(accountRepositoryProvider);
    final subscription = repository.sessions.listen(
      (session) => state = session,
      onError: (Object error, StackTrace stack) {
        // El SDK puede recuperar la conexión después. No concedemos un nuevo
        // permiso por este error ni mostramos sus detalles internos.
        state = repository.currentSession;
        ref.read(accountConnectionIssueProvider.notifier).setIssue(true);
      },
    );
    ref.onDispose(subscription.cancel);
    return repository.currentSession;
  }

  /// Sincroniza después de cambiar contraseña, porque userUpdated puede llegar
  /// antes de que el adaptador termine de abandonar el modo de recuperación.
  void synchronize() =>
      state = ref.read(accountRepositoryProvider).currentSession;
}

final accountConnectionIssueProvider =
    NotifierProvider<AccountConnectionIssue, bool>(AccountConnectionIssue.new);

/// Aviso recuperable para errores de enlaces o renovación, sin cerrar la app.
class AccountConnectionIssue extends Notifier<bool> {
  @override
  bool build() => false;
  void setIssue(bool value) => state = value;
}

/// La clave por usuario evita reutilizar el perfil de A al ingresar con B.
/// autoDispose descarta estos datos al abandonar la pantalla de cuenta.
final accountProfileProvider = FutureProvider.autoDispose
    .family<AccountProfile, String>((ref, userId) async {
      final repository = ref.watch(accountRepositoryProvider);
      if (repository.currentSession?.userId != userId) {
        throw const AccountFailure('Ingresá para continuar.');
      }
      final profile = await repository.loadProfile();
      if (repository.currentSession?.userId != userId) {
        throw const AccountFailure('La sesión cambió.');
      }
      return profile;
    });
