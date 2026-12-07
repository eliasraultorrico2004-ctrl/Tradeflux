import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../listings/presentation/listing_widgets.dart';
import '../application/social_providers.dart';
import 'social_widgets.dart';

/// Favoritos persistentes del titular. Los anuncios ocultos conservan una fila
/// removible, pero nunca se muestran fotos ni datos que RLS ya no permita leer.
class LiveFavoritesScreen extends ConsumerWidget {
  const LiveFavoritesScreen({required this.userId, super.key});
  final String userId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Favoritos'),
      actions: [
        IconButton(
          tooltip: 'Actualizar favoritos',
          onPressed:
              ref
                      .watch(favoritesProvider(userId))
                      .asData
                      ?.value
                      .pending
                      .isNotEmpty ==
                  true
              ? null
              : () => ref.invalidate(favoritesProvider(userId)),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ref
        .watch(favoritesProvider(userId))
        .when(
          data: (state) => RefreshIndicator(
            onRefresh: () async {
              if (state.pending.isNotEmpty) return;
              ref.invalidate(favoritesProvider(userId));
              try {
                await ref.read(favoritesProvider(userId).future);
              } catch (_) {
                /* El proveedor muestra el error y permite reintentar. */
              }
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                if (state.items.isEmpty)
                  const Text(
                    'Guardá productos con el corazón para encontrarlos aquí.',
                  ),
                for (final item in state.items)
                  if (item.listing != null)
                    ListingTile(listing: item.listing!)
                  else
                    Card(
                      child: ListTile(
                        title: const Text('Publicación no disponible'),
                        subtitle: const Text(
                          'El anuncio ya no está activo o no se puede consultar.',
                        ),
                        trailing: IconButton(
                          tooltip: 'Quitar favorito no disponible',
                          icon: const Icon(Icons.favorite),
                          onPressed: state.pending.contains(item.listingId)
                              ? null
                              : () async {
                                  try {
                                    await ref
                                        .read(
                                          favoritesProvider(userId).notifier,
                                        )
                                        .setSaved(item.listingId, false);
                                  } catch (error) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(socialError(error)),
                                            ),
                                          );
                                    }
                                  }
                                },
                        ),
                      ),
                    ),
                if (state.items.length == 100)
                  const Text('Se muestran tus últimos 100 favoritos.'),
              ],
            ),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(socialError(error)),
                  TextButton(
                    onPressed: () => ref.invalidate(favoritesProvider(userId)),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ),
        ),
  );
}
