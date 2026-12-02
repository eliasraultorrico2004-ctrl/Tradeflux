import 'package:flutter_test/flutter_test.dart';
import 'package:tradeflux/core/config/backend_config.dart';
import 'package:tradeflux/features/account/domain/account_repository.dart';

void main() {
  test(
    'La configuración solo admite HTTPS y clave publicable, nunca secretos',
    () {
      const key = 'sb_publishable_clave_de_prueba';
      expect(
        const BackendConfig(
          url: 'https://example.supabase.co',
          publishableKey: key,
        ).isValid,
        isTrue,
      );
      for (final url in [
        'http://example.supabase.co',
        'https://user:password@example.com',
        'https://example.com/auth',
        '',
      ]) {
        expect(BackendConfig(url: url, publishableKey: key).isValid, isFalse);
      }
      for (final invalid in [
        'sb_secret_no_empaquetar',
        'service_role',
        'eyJhbGciOiJIUzI1NiJ9',
        '',
      ]) {
        expect(
          BackendConfig(
            url: 'https://example.supabase.co',
            publishableKey: invalid,
          ).isValid,
          isFalse,
        );
      }
    },
  );

  test(
    'Correo, contraseña nueva y perfil respetan los contratos de cuenta',
    () {
      expect(validateAccountEmail(' andrea@example.com '), isNull);
      for (final email in ['', 'andrea', 'a@', 'a @example.com']) {
        expect(validateAccountEmail(email), isNotNull);
      }
      expect(validateNewPassword('1234567'), isNotNull);
      expect(validateNewPassword('contraseña larga'), isNull);
      expect(validateProfileText(' A '), isNotNull);
      expect(validateProfileText(' Tarija '), isNull);
      expect(validateProfileText('a' * 61), isNotNull);
    },
  );
}
