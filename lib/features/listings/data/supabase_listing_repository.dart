import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../domain/listing_repository.dart';

/// Acceso al catálogo y Storage con la clave publicable y los permisos de sesión.
/// Las políticas del servidor comprueban propiedad incluso con un cliente alterado.
class SupabaseListingRepository implements ListingRepository {
  SupabaseListingRepository(this._client);
  final sb.SupabaseClient _client;
  static const bucket = 'listing-photos';

  @override
  Future<List<Listing>> search(
    ListingQuery query, {
    int offset = 0,
  }) => _protect(() async {
    var request = _client.from('listings').select().eq('status', 'active');
    if (query.category != null) {
      request = request.eq('category', query.category!.name);
    }
    // Los valores se pasan como filtros, sin concatenar expresiones PostgREST
    // OR ni SQL. Escapamos los comodines para buscar texto literal.
    if (query.text.trim().isNotEmpty) {
      request = request.ilike('title', '%${_literal(query.text.trim())}%');
    }
    if (query.city.trim().isNotEmpty) {
      request = request.ilike('city', '%${_literal(query.city.trim())}%');
    }
    if (query.minPrice != null) {
      request = request.gte('price_centavos', query.minPrice!);
    }
    if (query.maxPrice != null) {
      request = request.lte('price_centavos', query.maxPrice!);
    }
    final rows = await request
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .range(offset, offset + 20);
    return rows.map(Listing.fromJson).toList();
  });

  @override
  Future<List<Listing>> own() => _protect(() async {
    final userId = _requireUser();
    final rows = await _client
        .from('listings')
        .select()
        .eq('owner_id', userId)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(100);
    _checkUser(userId);
    return rows.map(Listing.fromJson).toList();
  });

  @override
  Future<Listing?> find(String id) => _protect(() async {
    final row = await _client
        .from('listings')
        .select()
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Listing.fromJson(row);
  });

  @override
  Future<Uint8List> downloadPhoto(String path) =>
      _protect(() => _client.storage.from(bucket).download(path));

  @override
  Future<String> save({
    required String id,
    required ListingInput input,
    required List<String> keptPaths,
    required List<ListingPhoto> photos,
  }) => _protect(() async {
    final userId = _requireUser();
    input.validate();
    if (keptPaths.length + photos.length < 1 ||
        keptPaths.length + photos.length > ListingPhoto.maxCount) {
      throw const ListingFailure('Agregá entre 1 y 3 fotografías.');
    }
    final targetPaths = [
      ...keptPaths,
      ...photos.map((photo) => '$userId/$id/${photo.id}.${photo.extension}'),
    ];
    if (targetPaths.any((path) => !path.startsWith('$userId/$id/')) ||
        targetPaths.toSet().length != targetPaths.length) {
      throw const ListingFailure('Revisá las fotografías seleccionadas.');
    }
    var listing = await find(id);
    if (listing != null && listing.ownerId != userId) {
      throw const ListingFailure('Solo podés editar tus publicaciones.');
    }
    if (listing?.status == ListingStatus.sold) {
      throw const ListingFailure(
        'Una publicación vendida no admite nuevas ediciones.',
      );
    }
    if (listing == null) {
      // El servidor asigna owner_id y draft; el cliente no inserta ni permisos
      // ni estado activo. El ID estable hace seguro reintentar la creación.
      await _client
          .from('listings')
          .upsert(
            {'id': id, ...input.toJson()},
            onConflict: 'id',
            ignoreDuplicates: true,
          );
      listing = await find(id);
    }
    _checkUser(userId);
    if (listing == null || listing.ownerId != userId) {
      throw const ListingFailure('No pudimos preparar el borrador.');
    }
    final originalPaths = listing.photoPaths;
    final uploaded = <String>[...keptPaths];
    for (final photo in photos) {
      _checkUser(userId);
      if (photo.bytes.length > ListingPhoto.maxBytes) {
        throw const ListingFailure('Una fotografía supera los 5 MB.');
      }
      final path = '$userId/$id/${photo.id}.${photo.extension}';
      try {
        await _client.storage
            .from(bucket)
            .uploadBinary(
              path,
              photo.bytes,
              fileOptions: sb.FileOptions(
                contentType: photo.contentType,
                upsert: false,
              ),
            );
      } on sb.StorageException catch (error) {
        // Un 409 puede ser la respuesta perdida de una subida anterior. Los
        // nombres son UUID estables y Storage impide reemplazar su contenido.
        if (error.statusCode != '409' && error.statusCode != '400') rethrow;
        // Verificar que existe evita confundir otro error 400 con una subida.
        await _client.storage.from(bucket).download(path);
      }
      uploaded.add(path);
      _checkUser(userId);
      if (listing.status == ListingStatus.draft) {
        await _client
            .from('listings')
            .update({...input.toJson(), 'photo_paths': uploaded})
            .eq('id', id)
            .eq('status', 'draft');
      }
    }
    _checkUser(userId);
    // Las ediciones de un anuncio activo se publican de una vez al terminar
    // todas las subidas. Un fallo anterior conserva sus datos públicos previos.
    final nextStatus = listing.status == ListingStatus.paused
        ? 'paused'
        : 'active';
    final updated = await _client
        .from('listings')
        .update({
          ...input.toJson(),
          'photo_paths': targetPaths,
          'status': nextStatus,
        })
        .eq('id', id)
        .neq('status', 'sold')
        .select('id')
        .maybeSingle();
    if (updated == null) {
      throw const ListingFailure(
        'La publicación cambió. Volvé a cargarla antes de guardar.',
      );
    }
    _checkUser(userId);
    // Limpieza posterior al éxito: nunca borramos una foto todavía referenciada.
    // Si falla esta limpieza, el anuncio igualmente quedó guardado correctamente.
    final unused = originalPaths
        .where((path) => !targetPaths.contains(path))
        .toList();
    if (unused.isNotEmpty) {
      try {
        await _client.storage.from(bucket).remove(unused);
      } catch (_) {
        /* Huérfanos privados para mantenimiento posterior. */
      }
    }
    return id;
  });

  @override
  Future<void> changeStatus(String id, ListingStatus status) =>
      _protect(() async {
        final userId = _requireUser();
        if (status == ListingStatus.draft) {
          throw const ListingFailure(
            'Usá el formulario para guardar el borrador.',
          );
        }
        final result = await _client
            .from('listings')
            .update({'status': status.name})
            .eq('id', id)
            .eq('owner_id', userId)
            .neq('status', 'sold')
            .select('id')
            .maybeSingle();
        _checkUser(userId);
        if (result == null) {
          throw const ListingFailure(
            'No pudimos cambiar el estado. Actualizá tus publicaciones.',
          );
        }
      });

  String _requireUser() {
    final session = _client.auth.currentSession;
    if (session == null || session.isExpired) {
      throw const ListingFailure('Ingresá para publicar o editar.');
    }
    return session.user.id;
  }

  void _checkUser(String userId) {
    if (_requireUser() != userId) {
      throw const ListingFailure('La sesión cambió. Volvé a ingresar.');
    }
  }

  String _literal(String text) => text
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');

  Future<T> _protect<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ListingFailure {
      rethrow;
    } on sb.PostgrestException catch (error) {
      throw ListingFailure(
        error.code == '23514'
            ? 'Revisá los datos y comprobá que las fotos terminaron de subir.'
            : 'No pudimos guardar o consultar la publicación. Revisá tu conexión y sesión e intentá nuevamente.',
      );
    } catch (_) {
      throw const ListingFailure(
        'No pudimos completar la operación. Revisá la conexión y volvé a intentar.',
      );
    }
  }
}
