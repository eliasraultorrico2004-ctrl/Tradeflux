import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/application/account_providers.dart';
import '../domain/social_repository.dart';

/// Solo el arranque conectado instala el repositorio real. Las pruebas pueden
/// sustituirlo sin enviar mensajes ni cambiar favoritos de cuentas reales.
final socialRepositoryProvider = Provider<SocialRepository?>((ref) => null);

/// La familia por titular impide que una carga o un error de A aparezca al
/// cambiar a B. El router descarta además el formulario al cerrar sesión.
final favoritesProvider = AsyncNotifierProvider.autoDispose
    .family<FavoritesController, FavoriteData, String>(FavoritesController.new);

/// Instantánea del titular y operaciones pendientes, sin exponer cambios que
/// todavía no confirmó el servidor.
class FavoriteData {
  FavoriteData({
    required List<SavedListing> items,
    Set<String> pending = const {},
  }) : items = List.unmodifiable(items),
       pending = Set.unmodifiable(pending);
  final List<SavedListing> items;
  final Set<String> pending;
  bool contains(String id) => items.any((item) => item.listingId == id);
}

/// Centraliza cambios confirmados para que catálogo, detalle y pestaña muestren
/// el mismo favorito. Bloquea solicitudes simultáneas sobre el mismo anuncio.
class FavoritesController extends AsyncNotifier<FavoriteData> {
  FavoritesController(this.userId);
  final String userId;
  int _queryRevision = 0;
  @override
  Future<FavoriteData> build() async {
    final current = ref.watch(
      accountSessionProvider.select((value) => value?.userId),
    );
    if (current != userId) return FavoriteData(items: []);
    return FavoriteData(
      items: await ref.watch(socialRepositoryProvider)!.favorites(),
    );
  }

  /// Se solicita un estado explícito, no un toggle calculado tras la red. Un
  /// reintento de guardar/quitar es idempotente aunque se pierda su respuesta.
  Future<void> setSaved(String listingId, bool saved) async {
    final current = state.asData?.value;
    if (current == null || current.pending.contains(listingId)) return;
    state = AsyncData(
      FavoriteData(
        items: current.items,
        pending: {...current.pending, listingId},
      ),
    );
    bool currentUser() =>
        ref.mounted && ref.read(accountSessionProvider)?.userId == userId;
    try {
      final repository = ref.read(socialRepositoryProvider)!;
      await repository.setFavorite(listingId, saved);
      if (!currentUser()) return;
      final revision = ++_queryRevision;
      final updated = await repository.favorites();
      if (currentUser()) {
        state = AsyncData(
          FavoriteData(
            items: revision == _queryRevision
                ? updated
                : state.asData?.value.items ?? updated,
            pending: {...?state.asData?.value.pending}..remove(listingId),
          ),
        );
      }
    } catch (_) {
      if (currentUser()) {
        state = AsyncData(
          FavoriteData(
            items: state.asData?.value.items ?? current.items,
            pending: {...?state.asData?.value.pending}..remove(listingId),
          ),
        );
      }
      rethrow;
    }
  }
}

final inboxProvider = FutureProvider.autoDispose
    .family<List<TradeConversation>, String>((ref, userId) {
      final uid = ref.watch(
        accountSessionProvider.select((value) => value?.userId),
      );
      if (uid != userId) return [];
      return ref.watch(socialRepositoryProvider)!.inbox();
    });

// El SDK conserva y reconecta el canal. Un reintento adicional del proveedor
// crearía otra suscripción para el mismo corte de red; el usuario puede forzar
// una nueva conexión con el botón de reintento cuando lo necesite.
final inboxChangesProvider = StreamProvider.autoDispose.family<int, String>((
  ref,
  userId,
) {
  final uid = ref.watch(
    accountSessionProvider.select((value) => value?.userId),
  );
  if (uid != userId) return const Stream.empty();
  return ref.watch(socialRepositoryProvider)!.watchInbox();
}, retry: (_, _) => null);

final chatChangesProvider = StreamProvider.autoDispose
    .family<int, ({String userId, String id})>((ref, key) {
      final uid = ref.watch(
        accountSessionProvider.select((value) => value?.userId),
      );
      if (uid != key.userId) return const Stream.empty();
      return ref.watch(socialRepositoryProvider)!.watchConversation(key.id);
    }, retry: (_, _) => null);
