import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:tradeflux/features/account/data/supabase_account_repository.dart';
import 'package:tradeflux/features/account/domain/account_repository.dart';

const _userId = '11111111-1111-4111-8111-111111111111';

Map<String, dynamic> _user() => {
  'id': _userId,
  'aud': 'authenticated',
  'role': 'authenticated',
  'email': 'andrea@example.com',
  'created_at': '2026-12-02T00:00:00Z',
  'app_metadata': <String, dynamic>{},
  'user_metadata': <String, dynamic>{},
};

/// Token ficticio que solo se decodifica en el cliente de pruebas. No se envía
/// a Supabase ni tiene una firma válida para acceder a ningún proyecto.
Map<String, dynamic> _session() {
  String encode(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final token =
      '${encode({'alg': 'HS256', 'typ': 'JWT'})}.${encode({'sub': _userId, 'aud': 'authenticated', 'role': 'authenticated', 'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000})}.firmaficticia';
  return {
    'access_token': token,
    'refresh_token': 'refresh-de-prueba',
    'token_type': 'bearer',
    'expires_in': 3600,
    'user': _user(),
  };
}

http.Response _json(Object? value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {
    'content-type': 'application/json',
    'x-supabase-api-version': '2024-01-01',
  },
);

sb.SupabaseClient _client(
  Future<http.Response> Function(http.Request) handle,
) => sb.SupabaseClient(
  'https://example.supabase.co',
  'sb_publishable_clave_ficticia',
  httpClient: MockClient((request) async {
    final response = await handle(request);
    // PostgREST inspecciona también el método de la petición original. El doble
    // reproduce ese metadato como lo haría una respuesta HTTP real.
    return http.Response(
      response.body,
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }),
  authOptions: sb.AuthClientOptions(
    autoRefreshToken: false,
    pkceAsyncStorage: _MemoryPkceStorage(),
  ),
);

/// Conserva el verificador PKCE solo durante cada prueba, sin usar el disco.
class _MemoryPkceStorage implements sb.GotrueAsyncStorage {
  final _items = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => _items[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    _items[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _items.remove(key);
  }
}

void main() {
  test(
    'El retorno PKCE activa recuperación y una renovación no la cancela',
    () async {
      final requests = <http.Request>[];
      final client = _client((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/recover')) return _json({});
        if (request.url.path.endsWith('/user')) return _json(_user());
        return _json(_session());
      });
      addTearDown(client.dispose);
      final repository = SupabaseAccountRepository(client);
      final events = <AccountSession?>[];
      final subscription = repository.sessions.listen(events.add);
      addTearDown(subscription.cancel);
      await repository.requestPasswordReset('andrea@example.com');
      final reset = requests.single;
      expect(
        reset.url.queryParameters['redirect_to'],
        'bo.tradeflux.app://auth/callback',
      );
      expect((jsonDecode(reset.body) as Map)['code_challenge'], isNotEmpty);
      await client.auth.getSessionFromUrl(
        Uri.parse('bo.tradeflux.app://auth/callback?code=codigo-ficticio'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(events.last?.recoveringPassword, isTrue);
      await client.auth.refreshSession();
      await Future<void>.delayed(Duration.zero);
      expect(events.last?.recoveringPassword, isTrue);
      await repository.updatePassword('nueva contraseña de prueba');
      expect(repository.currentSession?.recoveringPassword, isFalse);
    },
  );

  test(
    'Ingreso recorta correo y conserva espacios intencionales de la contraseña',
    () async {
      late http.Request request;
      final client = _client((value) async {
        request = value;
        return _json(_session());
      });
      addTearDown(client.dispose);
      final repository = SupabaseAccountRepository(client);
      await repository.signIn(' andrea@example.com ', ' clave con espacios ');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['email'], 'andrea@example.com');
      expect(body['password'], ' clave con espacios ');
      expect(repository.currentSession?.userId, _userId);
      expect(request.url.queryParameters['grant_type'], 'password');
    },
  );

  test(
    'Un alta sin sesión exige confirmación y no autentica por tener un usuario',
    () async {
      final client = _client((_) async => _json(_user()));
      addTearDown(client.dispose);
      final repository = SupabaseAccountRepository(client);
      expect(
        await repository.signUp('andrea@example.com', 'contraseña larga'),
        isTrue,
      );
      expect(repository.currentSession, isNull);
    },
  );

  test(
    'Errores de acceso se traducen sin revelar los detalles del servidor',
    () async {
      final client = _client(
        (_) async => _json({
          'code': 'invalid_credentials',
          'msg': 'Internal provider detail',
        }, 400),
      );
      addTearDown(client.dispose);
      final repository = SupabaseAccountRepository(client);
      await expectLater(
        repository.signIn('andrea@example.com', 'incorrecta'),
        throwsA(
          isA<AccountFailure>().having(
            (error) => error.message,
            'mensaje',
            'Correo o contraseña incorrectos.',
          ),
        ),
      );
    },
  );

  test(
    'Perfil exige sesión y sus consultas solo incluyen el ID autenticado',
    () async {
      final requests = <http.Request>[];
      final client = _client((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/token')) return _json(_session());
        if (request.method == 'GET') {
          return _json([
            {'display_name': 'Andrea', 'city': 'Tarija'},
          ]);
        }
        if (request.method == 'PATCH') return _json({'id': _userId});
        return http.Response('', 201);
      });
      addTearDown(client.dispose);
      final repository = SupabaseAccountRepository(client);
      await expectLater(
        repository.loadProfile(),
        throwsA(isA<AccountFailure>()),
      );
      expect(requests, isEmpty);
      await repository.signIn('andrea@example.com', 'contraseña larga');
      expect((await repository.loadProfile()).name, 'Andrea');
      await repository.saveProfile(
        const AccountProfile(name: ' Andrea ', city: ' Sucre '),
      );
      final read = requests.firstWhere((request) => request.method == 'GET');
      expect(read.url.queryParameters['id'], 'eq.$_userId');
      final create = requests.firstWhere(
        (request) =>
            request.method == 'POST' && request.url.path.contains('/profiles'),
      );
      expect(jsonDecode(create.body), {
        'id': _userId,
        'display_name': 'Andrea',
        'city': 'Sucre',
      });
      expect(
        create.headers['prefer'],
        contains('resolution=ignore-duplicates'),
      );
      final update = requests.firstWhere(
        (request) => request.method == 'PATCH',
      );
      expect(update.url.queryParameters['id'], 'eq.$_userId');
      expect(jsonDecode(update.body), {
        'display_name': 'Andrea',
        'city': 'Sucre',
      });
    },
  );

  test(
    'Una actualización sin fila visible no informa un guardado exitoso',
    () async {
      final client = _client((request) async {
        if (request.url.path.endsWith('/token')) return _json(_session());
        return request.method == 'POST' ? http.Response('', 201) : _json(null);
      });
      addTearDown(client.dispose);
      final repository = SupabaseAccountRepository(client);
      await repository.signIn('andrea@example.com', 'contraseña larga');
      await expectLater(
        repository.saveProfile(
          const AccountProfile(name: 'Andrea', city: 'Tarija'),
        ),
        throwsA(isA<AccountFailure>()),
      );
    },
  );
}
