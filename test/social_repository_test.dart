import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:tradeflux/features/social/data/supabase_social_repository.dart';
import 'package:tradeflux/features/social/domain/social_repository.dart';

import 'support/fake_listing_repository.dart';
import 'support/fake_social_repository.dart';

const _uid = '11111111-1111-4111-8111-111111111111';
const _other = '44444444-4444-4444-8444-444444444444';
const _mid = '55555555-5555-4555-8555-555555555555';
Map<String, dynamic> _session(String uid) {
  String encode(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final token =
      '${encode({'alg': 'HS256', 'typ': 'JWT'})}.${encode({'sub': uid, 'aud': 'authenticated', 'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000})}.firmaficticia';
  return {
    'access_token': token,
    'refresh_token': 'refresh-prueba',
    'token_type': 'bearer',
    'expires_in': 3600,
    'user': {
      'id': uid,
      'email': 'prueba@example.invalid',
      'aud': 'authenticated',
      'role': 'authenticated',
      'app_metadata': <String, dynamic>{},
      'user_metadata': <String, dynamic>{},
      'created_at': '2026-12-04T00:00:00Z',
    },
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
  Future<http.Response> Function(http.Request) handle, {
  String Function()? actor,
}) => sb.SupabaseClient(
  'https://example.supabase.co',
  'sb_publishable_prueba',
  authOptions: const sb.AuthClientOptions(autoRefreshToken: false),
  httpClient: MockClient((request) async {
    final response = request.url.path.endsWith('/token')
        ? _json(_session(actor?.call() ?? _uid))
        : await handle(request);
    return http.Response.bytes(
      response.bodyBytes,
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }),
);
Map<String, dynamic> _message({
  String body = 'Hola',
  String sender = _uid,
  String conversation = socialChatId,
}) => {
  'id': _mid,
  'conversation_id': conversation,
  'sender_id': sender,
  'body': body,
  'created_at': '2026-12-04T12:00:00Z',
};

void main() {
  test('Sin sesión no se leen favoritos ni se abren conversaciones ni se envían mensajes', () async {
    var requests = 0;
    final client = _client((_) async {
      requests++;
      return _json({});
    });
    addTearDown(client.dispose);
    final repo = SupabaseSocialRepository(client);
    await expectLater(repo.favorites(), throwsA(isA<SocialFailure>()));
    await expectLater(repo.inbox(), throwsA(isA<SocialFailure>()));
    await expectLater(
      repo.contact(socialListingId),
      throwsA(isA<SocialFailure>()),
    );
    await expectLater(
      repo.send(id: _mid, conversationId: socialChatId, body: 'Hola'),
      throwsA(isA<SocialFailure>()),
    );
    expect(() => repo.watchInbox(), throwsA(isA<SocialFailure>()));
    expect(requests, 0);
  });

  test('Favoritos consultan el titular, conservan filas ocultas y atan escrituras a su sesión', () async {
    final requests = <http.Request>[];
    final client = _client((request) async {
      requests.add(request);
      if (request.method == 'GET') {
        return _json([
          {'listing_id': socialListingId, 'listings': null},
        ]);
      }
      return http.Response('', request.method == 'POST' ? 201 : 204);
    });
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(
      email: 'prueba@example.invalid',
      password: 'prueba',
    );
    final repo = SupabaseSocialRepository(client);
    expect((await repo.favorites()).single.listing, isNull);
    expect(requests.first.url.queryParameters['user_id'], 'eq.$_uid');
    await repo.setFavorite(socialListingId, true);
    await repo.setFavorite(socialListingId, false);
    expect(jsonDecode(requests[1].body), {
      'listing_id': socialListingId,
      'user_id': _uid,
    });
    expect(
      requests[1].headers['prefer'],
      contains('resolution=ignore-duplicates'),
    );
    expect(requests[2].url.queryParameters['user_id'], 'eq.$_uid');
    expect(
      requests[2].url.queryParameters['listing_id'],
      'eq.$socialListingId',
    );
  });

  test('Contacto existente no inserta otra conversación', () async {
    var creates = 0;
    final client = _client((request) async {
      if (request.method == 'POST') creates++;
      expect(request.url.queryParameters['buyer_id'], 'eq.$_uid');
      return _json([
        {'id': socialChatId},
      ]);
    });
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(
      email: 'prueba@example.invalid',
      password: 'prueba',
    );
    final repo = SupabaseSocialRepository(client);
    expect(await repo.contact(socialListingId), socialChatId);
    expect(await repo.contact(socialListingId), socialChatId);
    expect(creates, 0);
  });

  test('Contacto nuevo no elige vendedor ni título y usa una clave única por comprador/anuncio', () async {
    var exists = false;
    late http.Request created;
    final client = _client((request) async {
      if (request.method == 'POST') {
        created = request;
        exists = true;
        return http.Response('', 201);
      }
      return _json(
        exists
            ? [
                {'id': socialChatId},
              ]
            : [],
      );
    });
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(
      email: 'prueba@example.invalid',
      password: 'prueba',
    );
    expect(
      await SupabaseSocialRepository(client).contact(socialListingId),
      socialChatId,
    );
    expect(jsonDecode(created.body), {
      'listing_id': socialListingId,
      'buyer_id': _uid,
    });
    expect(created.url.queryParameters['on_conflict'], 'listing_id,buyer_id');
  });

  test('Cambiar de cuenta durante la consulta impide crear un chat desde la acción anterior', () async {
    var actor = _uid;
    var creates = 0;
    late sb.SupabaseClient client;
    client = _client((request) async {
      if (request.url.path.endsWith('/logout')) return _json({});
      if (request.method == 'POST') {
        creates++;
        return http.Response('', 201);
      }
      actor = _other;
      await client.auth.signInWithPassword(
        email: 'otro@example.invalid',
        password: 'prueba',
      );
      return _json([]);
    }, actor: () => actor);
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(
      email: 'prueba@example.invalid',
      password: 'prueba',
    );
    await expectLater(
      SupabaseSocialRepository(client).contact(socialListingId),
      throwsA(isA<SocialFailure>()),
    );
    expect(creates, 0);
  });

  test('Un envío con respuesta perdida se confirma reintentando el mismo ID sin sobrescribir', () async {
    var fail = true;
    Map<String, dynamic>? stored;
    final ids = <String>[];
    final client = _client((request) async {
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        ids.add(body['id'] as String);
        expect(body['sender_id'], _uid);
        expect(body.containsKey('created_at'), isFalse);
        expect(
          request.headers['prefer'],
          contains('resolution=ignore-duplicates'),
        );
        stored ??= _message(body: body['body'] as String);
        return fail
            ? _json({
                'code': 'P0001',
                'message': 'Respuesta de prueba perdida',
              }, 400)
            : http.Response('', 201);
      }
      return _json([stored]);
    });
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(
      email: 'prueba@example.invalid',
      password: 'prueba',
    );
    final repo = SupabaseSocialRepository(client);
    await expectLater(
      repo.send(id: _mid, conversationId: socialChatId, body: ' Hola '),
      throwsA(isA<SocialFailure>()),
    );
    fail = false;
    final sent = await repo.send(
      id: _mid,
      conversationId: socialChatId,
      body: ' Hola ',
    );
    expect(sent.id, _mid);
    expect(sent.body, 'Hola');
    expect(ids.toSet(), hasLength(1));
  });

  test(
    'Confirmación de envío valida autor, conversación y texto original',
    () async {
      for (final wrong in [
        _message(sender: _other),
        _message(conversation: socialListingId),
        _message(body: 'Texto distinto'),
      ]) {
        final client = _client(
          (request) async => request.method == 'POST'
              ? http.Response('', 201)
              : _json([wrong]),
        );
        await client.auth.signInWithPassword(
          email: 'prueba@example.invalid',
          password: 'prueba',
        );
        await expectLater(
          SupabaseSocialRepository(client)
              .send(id: _mid, conversationId: socialChatId, body: 'Hola'),
          throwsA(isA<SocialFailure>()),
        );
        await client.dispose();
      }
    },
  );

  test(
    'Paginación usa fecha e ID y rechaza cursores de otra conversación',
    () async {
      final requests = <http.Request>[];
      final client = _client((request) async {
        requests.add(request);
        return _json([]);
      });
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'prueba@example.invalid',
        password: 'prueba',
      );
      final repo = SupabaseSocialRepository(client);
      final before = TradeMessage.fromJson(_message());
      await repo.messages(socialChatId, before: before);
      expect(requests.single.url.queryParameters['limit'], '51');
      expect(
        requests.single.url.queryParameters['conversation_id'],
        'eq.$socialChatId',
      );
      expect(
        requests.single.url.queryParameters['or'],
        contains('id.lt.$_mid'),
      );
      expect(
        requests.single.url.queryParameters['or'],
        contains('created_at.eq.2026-12-04T12:00:00.000Z'),
      );
      await expectLater(
        repo.messages(socialListingId, before: before),
        throwsA(isA<SocialFailure>()),
      );
      expect(requests, hasLength(1));
    },
  );

  test('Los mensajes vacíos o excesivos se rechazan y Unicode cuenta caracteres, no bytes', () async {
    final requests = <http.Request>[];
    final unicode = '😀' * 600;
    final client = _client((request) async {
      requests.add(request);
      return request.method == 'POST'
          ? http.Response('', 201)
          : _json([_message(body: unicode)]);
    });
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(
      email: 'prueba@example.invalid',
      password: 'prueba',
    );
    final repo = SupabaseSocialRepository(client);
    for (final invalid in [' \n\t ', 'x' * 1001]) {
      await expectLater(
        repo.send(id: _mid, conversationId: socialChatId, body: invalid),
        throwsA(isA<SocialFailure>()),
      );
    }
    expect(requests, isEmpty);
    expect(
      (await repo.send(
        id: _mid,
        conversationId: socialChatId,
        body: unicode,
      )).body,
      unicode,
    );
  });

  test(
    'Un favorito activo se convierte al dominio sin exponer un perfil',
    () async {
      final client = _client(
        (_) async => _json([
          {
            'listing_id': socialListingId,
            'listings': {
              'id': socialListingId,
              'owner_id': _other,
              ...listingTestInput.toJson(),
              'status': 'active',
              'photo_paths': [],
              'created_at': '2026-12-04T12:00:00Z',
            },
          },
        ]),
      );
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'prueba@example.invalid',
        password: 'prueba',
      );
      final favorite = (await SupabaseSocialRepository(
        client,
      ).favorites()).single;
      expect(favorite.listing!.input.title, listingTestInput.title);
    },
  );
}
