import 'dart:async';

import 'package:tradeflux/features/account/domain/account_repository.dart';

/// Doble exclusivo de pruebas: no se importa desde lib ni envía correos.
class FakeAccountRepository implements AccountRepository {
  FakeAccountRepository({AccountSession? session}) {
    _session = session;
  }
  final _events = StreamController<AccountSession?>.broadcast();
  AccountSession? _session;
  final profiles = <String, AccountProfile>{};
  int signInCalls = 0;
  int signUpCalls = 0;
  int resetCalls = 0;
  int updatePasswordCalls = 0;
  bool confirmEmail = true;
  AccountFailure? nextFailure;
  Completer<void>? pendingSignIn;

  @override
  bool get available => true;
  @override
  AccountSession? get currentSession => _session;
  @override
  Stream<AccountSession?> get sessions => _events.stream;

  void emit(AccountSession? session) {
    _session = session;
    _events.add(session);
  }

  void emitError() =>
      _events.addError(const AccountFailure('Error de prueba.'));
  Future<void> dispose() => _events.close();

  void _failIfNeeded() {
    final failure = nextFailure;
    nextFailure = null;
    if (failure != null) throw failure;
  }

  @override
  Future<void> signIn(String email, String password) async {
    signInCalls++;
    await pendingSignIn?.future;
    _failIfNeeded();
    emit(AccountSession(userId: 'user-a', email: email.trim()));
  }

  @override
  Future<bool> signUp(String email, String password) async {
    signUpCalls++;
    _failIfNeeded();
    if (!confirmEmail) {
      emit(AccountSession(userId: 'user-a', email: email.trim()));
    }
    return confirmEmail;
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    resetCalls++;
    _failIfNeeded();
  }

  @override
  Future<void> updatePassword(String password) async {
    updatePasswordCalls++;
    _failIfNeeded();
    final previous = _session!;
    emit(AccountSession(userId: previous.userId, email: previous.email));
  }

  @override
  Future<void> signOut() async {
    _failIfNeeded();
    emit(null);
  }

  @override
  Future<AccountProfile> loadProfile() async {
    _failIfNeeded();
    return profiles[_session!.userId] ??
        const AccountProfile(name: '', city: '');
  }

  @override
  Future<void> saveProfile(AccountProfile profile) async {
    _failIfNeeded();
    profiles[_session!.userId] = profile;
  }
}
