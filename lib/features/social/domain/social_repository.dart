import '../../listings/domain/listing_repository.dart';

/// Un favorito permanece privado incluso si su anuncio deja de estar disponible.
/// En ese caso se conserva el ID para poder quitarlo, sin copiar datos ocultos.
class SavedListing {
  const SavedListing({required this.listingId, required this.listing});
  final String listingId;
  final Listing? listing;
}

/// Conversación de un comprador y un vendedor sobre un anuncio. El título es
/// una instantánea pública inicial y no expone el perfil privado de otra cuenta.
class TradeConversation {
  const TradeConversation({
    required this.id,
    required this.listingId,
    required this.buyerId,
    required this.sellerId,
    required this.title,
    required this.activityAt,
    this.lastBody,
  });
  final String id;
  final String listingId;
  final String buyerId;
  final String sellerId;
  final String title;
  final DateTime activityAt;
  final String? lastBody;
  bool contains(String userId) => userId == buyerId || userId == sellerId;

  factory TradeConversation.fromJson(Map<String, dynamic> row) =>
      TradeConversation(
        id: row['id'] as String,
        listingId: row['listing_id'] as String,
        buyerId: row['buyer_id'] as String,
        sellerId: row['seller_id'] as String,
        title: row['listing_title'] as String,
        activityAt: DateTime.parse(
          (row['activity_at'] ?? row['created_at']) as String,
        ),
        lastBody: row['last_body'] as String?,
      );
}

/// Mensaje confirmado por el servidor. Se ordena por fecha y UUID para paginar
/// sin perder mensajes que compartan la misma marca de tiempo.
class TradeMessage {
  const TradeMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
  });
  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final DateTime createdAt;
  factory TradeMessage.fromJson(Map<String, dynamic> row) => TradeMessage(
    id: row['id'] as String,
    conversationId: row['conversation_id'] as String,
    senderId: row['sender_id'] as String,
    body: row['body'] as String,
    createdAt: DateTime.parse(row['created_at'] as String),
  );
}

/// Error presentable sin mensajes internos de SQL, sesiones ni contenido ajeno.
class SocialFailure implements Exception {
  const SocialFailure(this.message);
  final String message;
}

/// Contrato de favoritos y chat reales. Las consultas se atan a la sesión actual
/// y el servidor vuelve a comprobar propiedad y participación en cada petición.
abstract class SocialRepository {
  Future<List<SavedListing>> favorites();
  Future<void> setFavorite(String listingId, bool saved);
  Future<List<TradeConversation>> inbox();
  Future<TradeConversation?> conversation(String id);

  /// Reutiliza la conversación de ese comprador o crea una nueva sobre un
  /// anuncio activo ajeno. El cliente no decide quién es el vendedor.
  Future<String> contact(String listingId);

  /// Devuelve los últimos 51 resultados en orden descendente: 50 visibles y un
  /// indicador de otra página. before debe proceder de un mensaje del servidor.
  Future<List<TradeMessage>> messages(
    String conversationId, {
    TradeMessage? before,
  });

  /// Solo informa éxito tras confirmar el ID, texto, autor y conversación. El
  /// mismo ID y texto deben conservarse durante un reintento de entrega incierta.
  Future<TradeMessage> send({
    required String id,
    required String conversationId,
    required String body,
  });

  /// Señales de cambios autorizados, sin transportar contenido por Broadcast.
  /// También emite al suscribirse/reconectar para recuperar cambios perdidos.
  Stream<int> watchInbox();
  Stream<int> watchConversation(String conversationId);
}
