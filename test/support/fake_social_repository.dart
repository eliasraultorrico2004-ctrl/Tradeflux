import 'dart:async';

import 'package:tradeflux/features/listings/domain/listing_repository.dart';
import 'package:tradeflux/features/social/domain/social_repository.dart';

import 'fake_listing_repository.dart';

const socialListingId = '22222222-2222-4222-8222-222222222222';
const socialChatId = '33333333-3333-4333-8333-333333333333';
String socialMessageId(int index) =>
    '00000000-0000-4000-8000-${index.toString().padLeft(12, '0')}';

TradeConversation testConversation({
  String id = socialChatId,
  String buyer = 'user-a',
  String seller = 'seller',
}) => TradeConversation(
  id: id,
  listingId: socialListingId,
  buyerId: buyer,
  sellerId: seller,
  title: 'Bicicleta de prueba',
  activityAt: DateTime.utc(2026, 12, 4),
);

/// Repositorio de pruebas sin red. Los actores y mensajes son sintéticos y no
/// se importan desde lib ni se envían a las cuentas del proyecto Supabase.
class FakeSocialRepository implements SocialRepository {
  FakeSocialRepository(this.userId, this.listings);
  final String? Function() userId;
  final FakeListingRepository listings;
  final favoriteIds = <String, Set<String>>{};
  final chats = <String, TradeConversation>{};
  final rows = <String, List<TradeMessage>>{};
  final sentIds = <String>[];
  final olderCursors = <TradeMessage>[];
  final _inboxChanges = StreamController<int>.broadcast();
  final _chatChanges = StreamController<int>.broadcast();
  int _revision = 1;
  int contactCalls = 0;
  bool loseNextSendResponse = false;
  bool failNextFavorite = false;

  Future<void> dispose() async {
    await _inboxChanges.close();
    await _chatChanges.close();
  }

  void notifyChat() {
    _chatChanges.add(++_revision);
    _inboxChanges.add(++_revision);
  }

  void breakChatConnection() => _chatChanges.addError(
    const SocialFailure('Error de conexión de prueba.'),
  );

  void seedMessages(int count, {int start = 1}) {
    final values = rows.putIfAbsent(socialChatId, () => []);
    for (var index = start; index < start + count; index++) {
      values.add(
        TradeMessage(
          id: socialMessageId(index),
          conversationId: socialChatId,
          senderId: 'seller',
          body: 'Mensaje $index',
          createdAt: DateTime.utc(2026, 12, 4, 10, 0, index),
        ),
      );
    }
  }

  @override
  Future<List<SavedListing>> favorites() async =>
      (favoriteIds[userId()] ?? {}).map((id) {
        final listing = listings.items[id];
        return SavedListing(
          listingId: id,
          listing:
              listing != null &&
                  (listing.status == ListingStatus.active ||
                      listing.ownerId == userId())
              ? listing
              : null,
        );
      }).toList();
  @override
  Future<void> setFavorite(String listingId, bool saved) async {
    if (failNextFavorite) {
      failNextFavorite = false;
      throw const SocialFailure('No se pudo guardar el favorito de prueba.');
    }
    final ids = favoriteIds.putIfAbsent(userId()!, () => {});
    saved ? ids.add(listingId) : ids.remove(listingId);
  }

  @override
  Future<List<TradeConversation>> inbox() async =>
      chats.values.where((chat) => chat.contains(userId()!)).toList();
  @override
  Future<TradeConversation?> conversation(String id) async {
    final chat = chats[id];
    return chat?.contains(userId()!) == true ? chat : null;
  }

  @override
  Future<String> contact(String listingId) async {
    contactCalls++;
    final listing = listings.items[listingId]!;
    if (listing.ownerId == userId() || listing.status != ListingStatus.active) {
      throw const SocialFailure('No se puede contactar.');
    }
    chats.putIfAbsent(
      socialChatId,
      () => testConversation(buyer: userId()!, seller: listing.ownerId),
    );
    return socialChatId;
  }

  @override
  Future<List<TradeMessage>> messages(
    String conversationId, {
    TradeMessage? before,
  }) async {
    if (await conversation(conversationId) == null) {
      throw const SocialFailure('Sin acceso.');
    }
    if (before != null) olderCursors.add(before);
    final list =
        (rows[conversationId] ?? [])
            .where(
              (row) =>
                  before == null ||
                  row.createdAt.isBefore(before.createdAt) ||
                  (row.createdAt == before.createdAt &&
                      row.id.compareTo(before.id) < 0),
            )
            .toList()
          ..sort((a, b) {
            final date = b.createdAt.compareTo(a.createdAt);
            return date == 0 ? b.id.compareTo(a.id) : date;
          });
    return list.take(51).toList();
  }

  @override
  Future<TradeMessage> send({
    required String id,
    required String conversationId,
    required String body,
  }) async {
    sentIds.add(id);
    final values = rows.putIfAbsent(conversationId, () => []);
    final existing = values.where((row) => row.id == id).firstOrNull;
    final message =
        existing ??
        TradeMessage(
          id: id,
          conversationId: conversationId,
          senderId: userId()!,
          body: body,
          createdAt: DateTime.utc(2026, 12, 4, 15),
        );
    if (existing == null) values.add(message);
    if (loseNextSendResponse) {
      loseNextSendResponse = false;
      throw const SocialFailure(
        'No pudimos confirmar el envío. Reintentá el mismo mensaje.',
      );
    }
    return message;
  }

  @override
  Stream<int> watchInbox() async* {
    yield ++_revision;
    yield* _inboxChanges.stream;
  }

  @override
  Stream<int> watchConversation(String conversationId) async* {
    yield ++_revision;
    yield* _chatChanges.stream;
  }
}
