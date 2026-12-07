import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/money.dart';
import '../application/listing_providers.dart';
import '../domain/listing_repository.dart';
import '../../social/application/social_providers.dart';
import '../../social/presentation/social_widgets.dart';

/// Descarga autorizada y estado recuperable: una foto dañada o una conexión
/// caída no destruyen la tarjeta. El tamaño de decodificación limita la memoria.
class ListingPhotoView extends ConsumerWidget {
  const ListingPhotoView({required this.path, super.key});
  final String path;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(listingPhotoProvider(path))
      .when(
        data: (bytes) => Image.memory(
          bytes,
          fit: BoxFit.cover,
          cacheWidth: 900,
          errorBuilder: (_, _, _) =>
              const Center(child: Icon(Icons.broken_image_outlined)),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: IconButton(
            tooltip: 'Reintentar cargar foto',
            onPressed: () => ref.invalidate(listingPhotoProvider(path)),
            icon: const Icon(Icons.refresh),
          ),
        ),
      );
}

/// Tarjeta del catálogo real. No ofrece favoritos locales ni un chat ficticio.
class ListingTile extends ConsumerWidget {
  const ListingTile({
    required this.listing,
    this.showStatus = false,
    super.key,
  });
  final Listing listing;
  final bool showStatus;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/listings/${listing.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 88,
              height: 88,
              child: listing.photoPaths.isEmpty
                  ? const Icon(Icons.photo_outlined, size: 40)
                  : ListingPhotoView(path: listing.photoPaths.first),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing.input.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    formatBolivianos(listing.input.priceCentavos),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('${listing.input.city} · ${listing.input.condition}'),
                  if (showStatus) Chip(label: Text(listing.status.label)),
                ],
              ),
            ),
            if (ref.watch(socialRepositoryProvider) != null)
              LiveFavoriteButton(
                listingId: listing.id,
                available: listing.status == ListingStatus.active,
              ),
          ],
        ),
      ),
    ),
  );
}

/// Error en español con salida de reintento, sin mostrar detalles del servidor.
class ListingErrorView extends StatelessWidget {
  const ListingErrorView({
    required this.error,
    required this.onRetry,
    super.key,
  });
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            error is ListingFailure
                ? (error as ListingFailure).message
                : 'No pudimos cargar las publicaciones.',
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Reintentar')),
      ],
    ),
  );
}
