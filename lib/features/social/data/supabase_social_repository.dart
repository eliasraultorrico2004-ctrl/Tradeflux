import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:uuid/uuid.dart';

import '../../listings/domain/listing_repository.dart';
import '../domain/social_repository.dart';

/// Acceso con permisos de la cuenta; nunca usa una clave de servicio para el chat.
class SupabaseSocialRepository implements SocialRepository {
  SupabaseSocialRepository(this._client);
  final sb.SupabaseClient _client;

  @override
  Future<List<SavedListing>> favorites() => _protect(() async {
    final uid = _user();
    final rows = await _client
        .from('favorites')
        .select('listing_id,listings(*)')
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .order('listing_id')
        .limit(100);
    _check(uid);
    return rows
        .map(
          (row) => SavedListing(
            listingId: row['listing_id'] as String,
            listing: row['listings'] == null
                ? null
                : Listing.fromJson(
                    Map<String, dynamic>.from(row['listings'] as Map),
                  ),
          ),
        )
        .toList();
  });

  @override
  Future<void> setFavorite(String listingId, bool saved) => _protect(() async {
    final uid = _user();
    if (saved) {
      await _client
          .from('favorites')
          .upsert(
            {'listing_id': listingId, 'user_id': uid},
            onConflict: 'user_id,listing_id',
            ignoreDuplicates: true,
          );
    } else {
      await _client
          .from('favorites')
          .delete()
          .eq('user_id', uid)
          .eq('listing_id', listingId);
    }
    _check(uid);
  });

  @override
  Future<List<TradeConversation>> inbox() => _protect(() async {
    final uid = _user();
    final rows = await _client
        .from('conversation_inbox')
        .select()
        .order('activity_at', ascending: false)
        .order('id', ascending: false)
        .limit(100);
    _check(uid);
    return rows.map(TradeConversation.fromJson).toList();
  });

  @override
  Future<TradeConversation?> conversation(String id) => _protect(() async {
    final uid = _user();
    final row = await _client
        .from('conversations')
        .select()
        .eq('id', id)
        .maybeSingle();
    _check(uid);
    return row == null ? null : TradeConversation.fromJson(row);
  });

  @override
  Future<String> contact(String listingId) => _protect(() async {
    final uid = _user();
    Future<Map<String, dynamic>?> existing() {
      _check(uid);
      return _client
          .from('conversations')
          .select('id')
          .eq('buyer_id', uid)
          .eq('listing_id', listingId)
          .maybeSingle();
    }

    var row = await existing();
    if (row == null) {
      // El índice único arbitra solicitudes simultáneas de dos dispositivos.
      // Incluimos el comprador capturado de la sesión; SQL lo valida contra
      // Auth y deriva vendedor/título. Otro token no puede heredar esta acción.
      _check(uid);
      try {
        await _client
            .from('conversations')
            .upsert(
              {'listing_id': listingId, 'buyer_id': uid},
              onConflict: 'listing_id,buyer_id',
              ignoreDuplicates: true,
            );
      } on sb.PostgrestException {
        // Si otro dispositivo creó el chat y el anuncio se pausó entre ambos
        // intentos, todavía podemos recuperar la conversación propia existente.
        row = await existing();
        if (row == null) rethrow;
      }
      row ??= await existing();
    }
    _check(uid);
    if (row == null) {
      throw const SocialFailure(
        'No pudimos abrir la conversación. Actualizá el anuncio y volvé a intentar.',
      );
    }
    return row['id'] as String;
  });

  @override
  Future<List<TradeMessage>> messages(
    String conversationId, {
    TradeMessage? before,
  }) => _protect(() async {
    final uid = _user();
    var query = _client
        .from('messages')
        .select()
        .eq('conversation_id', conversationId);
    if (before != null) {
      if (before.conversationId != conversationId ||
          !Uuid.isValidUUID(fromString: before.id)) {
        throw const SocialFailure(
          'Actualizá la conversación antes de cargar más mensajes.',
        );
      }
      // El cursor procede del servidor y el UUID se valida antes de construir
      // la expresión. No se concatena texto escrito por el usuario en filtros.
      final time = before.createdAt.toUtc().toIso8601String();
      query = query.or(
        'created_at.lt.$time,and(created_at.eq.$time,id.lt.${before.id})',
      );
    }
    final rows = await query
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(51);
    _check(uid);
    return rows.map(TradeMessage.fromJson).toList();
  });

  @override
  Future<TradeMessage> send({
    required String id,
    required String conversationId,
    required String body,
  }) => _protect(() async {
    final uid = _user();
    final text = body.trim();
    if (text.isEmpty ||
        text.runes.length > 1000 ||
        !Uuid.isValidUUID(fromString: id)) {
      throw const SocialFailure(
        'Escribí un mensaje de entre 1 y 1000 caracteres.',
      );
    }
    await _client
        .from('messages')
        .upsert(
          {
            'id': id,
            'conversation_id': conversationId,
            'sender_id': uid,
            'body': text,
          },
          onConflict: 'id',
          ignoreDuplicates: true,
        );
    _check(uid);
    final row = await _client
        .from('messages')
        .select()
        .eq('id', id)
        .maybeSingle();
    _check(uid);
    if (row == null ||
        row['sender_id'] != uid ||
        row['conversation_id'] != conversationId ||
        row['body'] != text) {
      throw const SocialFailure(
        'No pudimos confirmar la entrega. Reintentá el mismo mensaje.',
      );
    }
    return TradeMessage.fromJson(row);
  });

  @override
  Stream<int> watchInbox() => _watch();
  @override
  Stream<int> watchConversation(String conversationId) =>
      _watch(conversationId: conversationId);

  Stream<int> _watch({String? conversationId}) {
    final uid = _user();
    late StreamController<int> controller;
    sb.RealtimeChannel? channel;
    Timer? debounce;
    var revision = 0;
    var stopped = false;
    void emit() {
      if (!stopped && _client.auth.currentSession?.user.id == uid) {
        controller.add(++revision);
      }
    }

    void changed(sb.PostgresChangePayload _) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 150), emit);
    }

    controller = StreamController<int>(
      onListen: () {
        channel = _client
            .channel('tradeflux-${const Uuid().v4()}')
            .onPostgresChanges(
              event: sb.PostgresChangeEvent.insert,
              schema: 'public',
              table: 'messages',
              filter: conversationId == null
                  ? null
                  : sb.PostgresChangeFilter(
                      type: sb.PostgresChangeFilterType.eq,
                      column: 'conversation_id',
                      value: conversationId,
                    ),
              callback: changed,
            );
        if (conversationId == null) {
          channel!.onPostgresChanges(
            event: sb.PostgresChangeEvent.insert,
            schema: 'public',
            table: 'conversations',
            callback: changed,
          );
        }
        channel!.subscribe((status, error) {
          if (stopped) return;
          if (status == sb.RealtimeSubscribeStatus.subscribed) {
            emit();
          } else if (status == sb.RealtimeSubscribeStatus.channelError ||
              status == sb.RealtimeSubscribeStatus.timedOut ||
              status == sb.RealtimeSubscribeStatus.closed) {
            controller.addError(
              const SocialFailure(
                'La actualización automática está interrumpida. Podés actualizar y reintentar.',
              ),
            );
          }
        });
      },
      onCancel: () async {
        stopped = true;
        debounce?.cancel();
        if (channel != null) await _client.removeChannel(channel!);
      },
    );
    return controller.stream;
  }

  String _user() {
    final session = _client.auth.currentSession;
    if (session == null || session.isExpired) {
      throw const SocialFailure(
        'Ingresá para consultar tus favoritos y mensajes.',
      );
    }
    return session.user.id;
  }

  void _check(String uid) {
    if (_user() != uid) {
      throw const SocialFailure('La sesión cambió. Volvé a ingresar.');
    }
  }

  Future<T> _protect<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on SocialFailure {
      rethrow;
    } on sb.PostgrestException catch (error) {
      throw SocialFailure(
        error.code == '23514' || error.code == '42501'
            ? 'No está permitido realizar esta acción. Comprobá que el anuncio esté activo y que participes en la conversación.'
            : 'No pudimos completar la operación. Actualizá los datos e intentá nuevamente.',
      );
    } catch (_) {
      throw const SocialFailure(
        'No pudimos conectar. Revisá tu conexión y volvé a intentar.',
      );
    }
  }
}
