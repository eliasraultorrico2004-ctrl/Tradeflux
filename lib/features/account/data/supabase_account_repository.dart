import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../core/config/backend_config.dart';
import '../domain/account_repository.dart';

/// Adaptador de Supabase: traduce errores y mantiene las operaciones de cuenta
/// separadas de los productos y conversaciones ficticios del prototipo.
class SupabaseAccountRepository implements AccountRepository {
  SupabaseAccountRepository(this._client);
  final sb.SupabaseClient _client;
  bool _recoveringPassword = false;

  @override
  bool get available => true;
  @override
  AccountSession? get currentSession {
    final session = _client.auth.currentSession;
    if (session == null) return null;
    return AccountSession(
      userId: session.user.id,
      email: session.user.email ?? '',
      recoveringPassword: _recoveringPassword,
    );
  }

  @override
  Stream<AccountSession?> get sessions =>
      _client.auth.onAuthStateChange.map((event) {
        // Una renovación de token no debe cerrar el formulario de recuperación.
        // Solo salimos de este flujo al guardar la nueva contraseña o cerrar sesión.
        if (event.event == sb.AuthChangeEvent.passwordRecovery) {
          _recoveringPassword = true;
        }
        if (event.session == null) _recoveringPassword = false;
        return currentSession;
      });

  @override
  Future<void> signIn(String email, String password) => _protect(() async {
    _validateCredentials(email, password, creating: false);
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  });

  @override
  Future<bool> signUp(String email, String password) => _protect(() async {
    _validateCredentials(email, password, creating: true);
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: BackendConfig.authCallback,
    );
    return response.session == null;
  });

  @override
  Future<void> requestPasswordReset(String email) => _protect(() async {
    if (validateAccountEmail(email) != null) {
      throw const AccountFailure('Revisá el correo.');
    }
    await _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: BackendConfig.authCallback,
    );
  });

  @override
  Future<void> updatePassword(String password) => _protect(() async {
    _requireUser();
    if (validateNewPassword(password) != null) {
      throw const AccountFailure('Usá al menos 8 caracteres.');
    }
    await _client.auth.updateUser(sb.UserAttributes(password: password));
    _recoveringPassword = false;
  });

  @override
  Future<void> signOut() => _protect(() async {
    // El cierre afecta a este dispositivo; no desconecta otros dispositivos del
    // titular. Los formularios privados desaparecen al recibirse signedOut.
    await _client.auth.signOut(scope: sb.SignOutScope.local);
  });

  @override
  Future<AccountProfile> loadProfile() => _protect(() async {
    final userId = _requireUser();
    final row = await _client
        .from('profiles')
        .select('display_name, city')
        .eq('id', userId)
        .maybeSingle();
    // El perfil se crea cuando el titular completa sus datos. No se necesita un
    // trigger con privilegios elevados en el alta de auth.users.
    return row == null
        ? const AccountProfile(name: '', city: '')
        : AccountProfile(
            name: row['display_name'] as String,
            city: row['city'] as String,
          );
  });

  @override
  Future<void> saveProfile(AccountProfile profile) => _protect(() async {
    final userId = _requireUser();
    if (validateProfileText(profile.name) != null ||
        validateProfileText(profile.city) != null) {
      throw const AccountFailure('Revisá el nombre y la ciudad.');
    }
    final values = {
      'display_name': profile.name.trim(),
      'city': profile.city.trim(),
    };
    // DO NOTHING permite crear por primera vez sin sobrescribir otra edición.
    // La actualización posterior solo modifica columnas editables, nunca el ID.
    await _client
        .from('profiles')
        .upsert(
          {'id': userId, ...values},
          onConflict: 'id',
          ignoreDuplicates: true,
        );
    final row = await _client
        .from('profiles')
        .update(values)
        .eq('id', userId)
        .select('id')
        .maybeSingle();
    if (row == null || _client.auth.currentSession?.user.id != userId) {
      throw const AccountFailure('La sesión cambió. Volvé a ingresar.');
    }
  });

  String _requireUser() {
    final session = _client.auth.currentSession;
    if (session == null || session.isExpired) {
      throw const AccountFailure('Ingresá para continuar.');
    }
    return session.user.id;
  }

  void _validateCredentials(
    String email,
    String password, {
    required bool creating,
  }) {
    if (validateAccountEmail(email) != null ||
        password.isEmpty ||
        (creating && validateNewPassword(password) != null)) {
      throw const AccountFailure('Revisá el correo y la contraseña.');
    }
  }

  Future<T> _protect<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AccountFailure {
      rethrow;
    } on sb.AuthException catch (error) {
      final message = switch (error.code) {
        'invalid_credentials' => 'Correo o contraseña incorrectos.',
        'email_not_confirmed' => 'Confirmá tu correo antes de ingresar.',
        'over_email_send_rate_limit' || 'over_request_rate_limit' =>
          'Esperá unos minutos antes de volver a intentarlo.',
        'weak_password' =>
          'Elegí una contraseña más segura, de al menos 8 caracteres.',
        'same_password' => 'Elegí una contraseña diferente a la anterior.',
        'reauthentication_needed' =>
          'Volvé a ingresar antes de cambiar tu contraseña.',
        _ => 'No pudimos completar la solicitud. Revisá los datos o intentá nuevamente.',
      };
      throw AccountFailure(message);
    } catch (_) {
      throw const AccountFailure(
        'No pudimos conectar con tu cuenta. Revisá la conexión e intentá nuevamente.',
      );
    }
  }
}
