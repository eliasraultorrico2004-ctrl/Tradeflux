import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:tradeflux/features/catalog/domain/product.dart';
import 'package:tradeflux/features/listings/data/supabase_listing_repository.dart';
import 'package:tradeflux/features/listings/domain/listing_repository.dart';

import 'support/fake_listing_repository.dart';

const uid = '11111111-1111-4111-8111-111111111111';
const lid = '22222222-2222-4222-8222-222222222222';
const path = '$uid/$lid/photo.png';

Map<String, dynamic> row({
  String status = 'draft',
  List<String> paths = const [],
}) => {
  'id': lid,
  'owner_id': uid,
  ...listingTestInput.toJson(),
  'status': status,
  'photo_paths': paths,
  'created_at': '2026-12-04T00:00:00Z',
};
Map<String, dynamic> sessionJson() {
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
      'email': 'a@example.invalid',
      'aud': 'authenticated',
      'role': 'authenticated',
      'app_metadata': <String, dynamic>{},
      'user_metadata': <String, dynamic>{},
      'created_at': '2026-12-04T00:00:00Z',
    },
  };
}

http.Response json(Object? value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {
    'content-type': 'application/json',
    'x-supabase-api-version': '2024-01-01',
  },
);

/// Cliente sin red real. Conserva request en las respuestas, como requiere
/// PostgREST, y utiliza un token ficticio que ningún servidor aceptaría.
sb.SupabaseClient clientFor(
  Future<http.Response> Function(http.Request) handle,
) => sb.SupabaseClient(
  'https://example.supabase.co',
  'sb_publishable_prueba',
  authOptions: const sb.AuthClientOptions(autoRefreshToken: false),
  httpClient: MockClient((request) async {
    final response = request.url.path.endsWith('/token')
        ? json(sessionJson())
        : await handle(request);
    return http.Response.bytes(
      response.bodyBytes,
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }),
);

void main() {
  test('Catálogo combina filtros y orden estable en el servidor, 21 filas por página', () async {
    late http.Request captured;
    final client = clientFor((request) async {
      captured = request;
      return json([
        row(status: 'active', paths: [path]),
      ]);
    });
    addTearDown(client.dispose);
    final repository = SupabaseListingRepository(client);
    final result = await repository.search(
      const ListingQuery(
        text: '50%_',
        city: 'Tarija',
        category: ProductCategory.sports,
        minPrice: 100,
        maxPrice: 20000,
      ),
      offset: 20,
    );
    expect(result.single.status, ListingStatus.active);
    expect(captured.url.queryParameters['status'], 'eq.active');
    expect(captured.url.queryParameters['title'], r'ilike.%50\%\_%');
    expect(captured.url.queryParameters['category'], 'eq.sports');
    expect(captured.url.queryParameters['city'], 'ilike.%Tarija%');
    expect(captured.url.queryParameters['offset'], '20');
    expect(captured.url.queryParameters['limit'], '21');
    expect(
      captured.url.queryParameters['order'],
      'created_at.desc.nullslast,id.desc.nullslast',
    );
    expect(
      captured.url.queryParametersAll['price_centavos'],
      containsAll(['gte.100', 'lte.20000']),
    );
  });

  test('Sin sesión no se suben archivos ni se guardan publicaciones', () async {
    var requests = 0;
    final client = clientFor((_) async {
      requests++;
      return json({});
    });
    addTearDown(client.dispose);
    await expectLater(
      SupabaseListingRepository(client).save(
        id: lid,
        input: listingTestInput,
        keptPaths: [],
        photos: [ListingPhoto.fromBytes('photo', listingTestPng)],
      ),
      throwsA(isA<ListingFailure>()),
    );
    expect(requests, 0);
  });

  test(
    'Crea borrador, sube la foto y solo entonces activa el anuncio',
    () async {
      Map<String, dynamic>? stored;
      final events = <String>[];
      final client = clientFor((request) async {
        if (request.url.path.contains('/storage/')) {
          events.add('upload');
          expect(request.headers['x-upsert'], 'false');
          return json({'Key': 'listing-photos/$path'});
        }
        if (request.method == 'GET') {
          return json(stored == null ? [] : [stored]);
        }
        if (request.method == 'POST') {
          final body = jsonDecode(request.body) as Map;
          expect(body.containsKey('owner_id'), isFalse);
          expect(body.containsKey('status'), isFalse);
          events.add('draft');
          stored = row();
          return http.Response('', 201);
        }
        final values = jsonDecode(request.body) as Map<String, dynamic>;
        stored!.addAll(values);
        if (values['status'] == 'active') {
          events.add('active');
          return json({'id': lid});
        }
        return http.Response('', 204);
      });
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'a@example.invalid',
        password: 'prueba',
      );
      final saved = await SupabaseListingRepository(client).save(
        id: lid,
        input: listingTestInput,
        keptPaths: [],
        photos: [ListingPhoto.fromBytes('photo', listingTestPng)],
      );
      expect(saved, lid);
      expect(events, ['draft', 'upload', 'active']);
      expect(stored!['photo_paths'], [path]);
      expect(stored!['price_centavos'], 12550);
    },
  );

  test(
    'Error de subida deja el borrador y permite reintentar sin duplicarlo',
    () async {
      Map<String, dynamic>? stored;
      var fail = true;
      var creates = 0;
      var activations = 0;
      final client = clientFor((request) async {
        if (request.url.path.contains('/storage/')) {
          return fail
              ? json({
                  'message': 'rejected',
                  'statusCode': '403',
                  'error': 'Unauthorized',
                }, 403)
              : json({'Key': 'listing-photos/$path'});
        }
        if (request.method == 'GET') {
          return json(stored == null ? [] : [stored]);
        }
        if (request.method == 'POST') {
          creates++;
          stored = row();
          return http.Response('', 201);
        }
        final values = jsonDecode(request.body) as Map<String, dynamic>;
        stored!.addAll(values);
        if (values['status'] == 'active') {
          activations++;
          return json({'id': lid});
        }
        return http.Response('', 204);
      });
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'a@example.invalid',
        password: 'prueba',
      );
      final repository = SupabaseListingRepository(client);
      Future<String> save() => repository.save(
        id: lid,
        input: listingTestInput,
        keptPaths: [],
        photos: [ListingPhoto.fromBytes('photo', listingTestPng)],
      );
      await expectLater(save(), throwsA(isA<ListingFailure>()));
      expect(stored!['status'], 'draft');
      expect(activations, 0);
      fail = false;
      await save();
      expect(creates, 1);
      expect(activations, 1);
    },
  );

  test(
    'Un conflicto de foto solo se acepta si el archivo ya puede descargarse',
    () async {
      var verified = false;
      final client = clientFor((request) async {
        if (request.url.path.contains('/storage/')) {
          if (request.method == 'POST') {
            return json({
              'message': 'Already exists',
              'statusCode': '409',
              'error': 'Duplicate',
            }, 409);
          }
          verified = true;
          return http.Response.bytes(listingTestPng, 200);
        }
        if (request.method == 'GET') return json([row()]);
        final values = jsonDecode(request.body) as Map;
        if (values['status'] == 'active') {
          expect(verified, isTrue);
          return json({'id': lid});
        }
        return http.Response('', 204);
      });
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'a@example.invalid',
        password: 'prueba',
      );
      await SupabaseListingRepository(client).save(
        id: lid,
        input: listingTestInput,
        keptPaths: [],
        photos: [ListingPhoto.fromBytes('photo', listingTestPng)],
      );
      expect(verified, isTrue);
    },
  );

  test(
    'Cerrar sesión durante una subida impide activar después el anuncio',
    () async {
      var activated = false;
      late sb.SupabaseClient client;
      client = clientFor((request) async {
        if (request.url.path.endsWith('/logout')) return json({});
        if (request.url.path.contains('/storage/')) {
          await client.auth.signOut(scope: sb.SignOutScope.local);
          return json({'Key': 'listing-photos/$path'});
        }
        if (request.method == 'GET') return json([row()]);
        final values = jsonDecode(request.body) as Map;
        if (values['status'] == 'active') activated = true;
        return json({'id': lid});
      });
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'a@example.invalid',
        password: 'prueba',
      );
      await expectLater(
        SupabaseListingRepository(client).save(
          id: lid,
          input: listingTestInput,
          keptPaths: [],
          photos: [ListingPhoto.fromBytes('photo', listingTestPng)],
        ),
        throwsA(isA<ListingFailure>()),
      );
      expect(activated, isFalse);
    },
  );

  test(
    'Una edición conserva el estado pausado y solo limpia fotos retiradas',
    () async {
      List<dynamic>? deleted;
      final client = clientFor((request) async {
        if (request.url.path.contains('/storage/')) {
          deleted = (jsonDecode(request.body) as Map)['prefixes'] as List;
          return json([]);
        }
        if (request.method == 'GET') {
          return json([
            row(status: 'paused', paths: [path, '$uid/$lid/old.png']),
          ]);
        }
        final values = jsonDecode(request.body) as Map;
        expect(values['status'], 'paused');
        expect(values['photo_paths'], [path]);
        return json({'id': lid});
      });
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'a@example.invalid',
        password: 'prueba',
      );
      await SupabaseListingRepository(
        client,
      ).save(id: lid, input: listingTestInput, keptPaths: [path], photos: []);
      expect(deleted, ['$uid/$lid/old.png']);
    },
  );

  test('Fotografías rechazan formato o tamaño inválido y conservan bytes inmutables', () {
    final bytes = Uint8List.fromList(listingTestPng);
    final photo = ListingPhoto.fromBytes('photo', bytes);
    bytes[0] = 0;
    expect(photo.bytes[0], 137);
    expect(photo.contentType, 'image/png');
    expect(
      () => ListingPhoto.fromBytes('bad', Uint8List.fromList([1, 2, 3])),
      throwsA(isA<ListingFailure>()),
    );
    expect(
      () =>
          ListingPhoto.fromBytes('large', Uint8List(ListingPhoto.maxBytes + 1)),
      throwsA(isA<ListingFailure>()),
    );
  });
}
