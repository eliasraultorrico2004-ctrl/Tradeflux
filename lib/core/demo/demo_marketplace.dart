import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/catalog/data/demo_products.dart';
import '../../features/catalog/domain/product.dart';
import '../../features/messages/domain/demo_message.dart';
import '../../features/profile/domain/demo_profile.dart';

/// Mantiene una única sesión de ejemplo para que las cinco pestañas compartan
/// favoritos, publicaciones, conversaciones y perfil sin conexiones externas.
final demoMarketplaceProvider =
    NotifierProvider<DemoMarketplaceController, DemoMarketplaceState>(
      DemoMarketplaceController.new,
    );

/// Instantánea inmutable: cada cambio crea colecciones nuevas para que Riverpod
/// avise a las pantallas. Las colecciones no se pueden modificar desde un widget.
class DemoMarketplaceState {
  DemoMarketplaceState({
    required List<Product> products,
    Set<String> favoriteIds = const {},
    Set<String> ownProductIds = const {},
    Map<String, List<DemoMessage>> messages = const {},
    this.profile = const DemoProfile(name: 'Usuario de ejemplo', city: ''),
  }) : products = List.unmodifiable(products),
       favoriteIds = Set.unmodifiable(favoriteIds),
       ownProductIds = Set.unmodifiable(ownProductIds),
       messages = Map.unmodifiable(
         messages.map(
           (id, items) => MapEntry(id, List<DemoMessage>.unmodifiable(items)),
         ),
       );

  final List<Product> products;
  final Set<String> favoriteIds;
  final Set<String> ownProductIds;
  final Map<String, List<DemoMessage>> messages;
  final DemoProfile profile;

  /// Una ruta puede apuntar a un ID inexistente; devuelve null en vez de fallar.
  Product? productById(String id) {
    for (final product in products) {
      if (product.id == id) return product;
    }
    return null;
  }

  DemoMarketplaceState copyWith({
    List<Product>? products,
    Set<String>? favoriteIds,
    Set<String>? ownProductIds,
    Map<String, List<DemoMessage>>? messages,
    DemoProfile? profile,
  }) => DemoMarketplaceState(
    products: products ?? this.products,
    favoriteIds: favoriteIds ?? this.favoriteIds,
    ownProductIds: ownProductIds ?? this.ownProductIds,
    messages: messages ?? this.messages,
    profile: profile ?? this.profile,
  );
}

/// Aplica las acciones de la vista previa. No autentica cuentas ni realiza
/// publicaciones reales: al reiniciar el proceso se restauran los ejemplos.
class DemoMarketplaceController extends Notifier<DemoMarketplaceState> {
  int _nextPreviewId = 0;

  @override
  DemoMarketplaceState build() => DemoMarketplaceState(
    products: demoProducts,
    messages: {
      'demo-chair': [
        DemoMessage(
          text: 'Hola, ¿la silla sigue disponible?',
          isFromMe: true,
          sentAt: DateTime.now().subtract(const Duration(minutes: 20)),
        ),
        DemoMessage(
          text: 'Sí, está disponible. Esta conversación es de ejemplo.',
          isFromMe: false,
          sentAt: DateTime.now().subtract(const Duration(minutes: 18)),
        ),
      ],
    },
  );

  /// Ignora IDs inexistentes para que un enlace inválido no cree un favorito.
  void toggleFavorite(String productId) {
    if (state.productById(productId) == null) return;
    final favorites = {...state.favoriteIds};
    if (!favorites.add(productId)) favorites.remove(productId);
    state = state.copyWith(favoriteIds: favorites);
  }

  /// Guarda una publicación local validada y permite reconocerla como propia.
  /// La comprobación aquí protege el estado aunque la acción no venga del form.
  Product createPreview({
    required String title,
    required String description,
    required int priceCentavos,
    required String city,
    required String condition,
    required ProductCategory category,
    required bool hasExamplePhoto,
  }) {
    if (title.trim().length < 3 ||
        description.trim().length < 15 ||
        city.trim().length < 2 ||
        priceCentavos <= 0 ||
        !hasExamplePhoto ||
        !const ['Nuevo', 'Usado'].contains(condition)) {
      throw ArgumentError('Los datos de la publicación no son válidos.');
    }
    final product = Product(
      id: 'preview-${++_nextPreviewId}',
      title: title.trim(),
      description: description.trim(),
      priceCentavos: priceCentavos,
      city: city.trim(),
      condition: condition,
      category: category,
    );
    state = state.copyWith(
      products: [product, ...state.products],
      ownProductIds: {...state.ownProductIds, product.id},
    );
    return product;
  }

  /// Solo crea conversaciones para productos ajenos de la vista previa.
  bool startConversation(String productId) {
    if (state.productById(productId) == null ||
        state.ownProductIds.contains(productId)) {
      return false;
    }
    if (!state.messages.containsKey(productId)) {
      state = state.copyWith(messages: {...state.messages, productId: []});
    }
    return true;
  }

  /// Evita mensajes vacíos y el contacto consigo mismo. Todo queda en memoria.
  bool sendMessage(String productId, String text) {
    final cleanedText = text.trim();
    if (cleanedText.isEmpty ||
        cleanedText.length > 1000 ||
        !startConversation(productId)) {
      return false;
    }
    state = state.copyWith(
      messages: {
        ...state.messages,
        productId: [
          ...state.messages[productId]!,
          DemoMessage(
            text: cleanedText,
            isFromMe: true,
            sentAt: DateTime.now(),
          ),
        ],
      },
    );
    return true;
  }

  /// Edita únicamente la identidad de ejemplo; no crea una cuenta real.
  void updateProfile({required String name, required String city}) {
    if (name.trim().length < 2 || city.trim().length < 2) {
      throw ArgumentError('Completá el nombre y la ciudad.');
    }
    state = state.copyWith(
      profile: DemoProfile(name: name.trim(), city: city.trim()),
    );
  }
}
