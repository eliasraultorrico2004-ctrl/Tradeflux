import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/money.dart';
import '../../account/application/account_providers.dart';
import '../application/listing_providers.dart';
import '../domain/listing_repository.dart';
import 'listing_widgets.dart';
import '../../social/application/social_providers.dart';
import '../../social/presentation/social_widgets.dart';

/// Lista privada de las últimas 100 publicaciones, incluidos borradores que
/// permiten recuperar una subida interrumpida sin exponerlos al visitante.
class LiveOwnListingsScreen extends ConsumerWidget {
  const LiveOwnListingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownListingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis publicaciones'),
        actions: [
          IconButton(
            tooltip: 'Actualizar mis publicaciones',
            onPressed: () => ref.invalidate(ownListingsProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: listings.when(
        data: (items) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            FilledButton.icon(
              onPressed: () => context.go('/publish'),
              icon: const Icon(Icons.add),
              label: const Text('Publicar un producto'),
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              const Text(
                'Todavía no tenés publicaciones. Creá la primera con tus propias fotos.',
              ),
            ...items.map(
              (item) => ListingTile(listing: item, showStatus: true),
            ),
            if (items.length == 100)
              const Text('Se muestran las últimas 100 publicaciones.'),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ListingErrorView(
          error: error,
          onRetry: () => ref.invalidate(ownListingsProvider),
        ),
      ),
    );
  }
}

/// Detalle autorizado por RLS: un anuncio pausado o vendido desaparece para
/// visitantes, mientras su propietario conserva las opciones de gestión.
class LiveListingDetailScreen extends ConsumerStatefulWidget {
  const LiveListingDetailScreen({required this.id, super.key});
  final String id;
  @override
  ConsumerState<LiveListingDetailScreen> createState() =>
      _LiveListingDetailScreenState();
}

class _LiveListingDetailScreenState
    extends ConsumerState<LiveListingDetailScreen> {
  bool _busy = false;
  Object? _error;
  Future<void> _contact() async {
    if (_busy) return;
    final userId = ref.read(accountSessionProvider)?.userId;
    if (userId == null) {
      context.push(
        '/auth/login?next=${Uri.encodeComponent('/listings/${widget.id}')}',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final conversationId = await ref
          .read(socialRepositoryProvider)!
          .contact(widget.id);
      if (mounted) {
        ref.invalidate(inboxProvider(userId));
        context.push('/conversations/$conversationId');
      }
    } catch (error) {
      if (mounted) setState(() => _error = ListingFailure(socialError(error)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change(ListingStatus status) async {
    if (_busy) return;
    if (status == ListingStatus.sold) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Marcar como vendido?'),
          content: const Text(
            'El anuncio saldrá del catálogo. Este cambio no se puede deshacer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Marcar vendido'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(listingRepositoryProvider)!
          .changeStatus(widget.id, status);
      if (mounted) refreshListings(ref, widget.id);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(listingDetailProvider(widget.id));
    final userId = ref.watch(accountSessionProvider)?.userId;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle del producto'),
        actions: [
          if (ref.watch(socialRepositoryProvider) != null &&
              detail.asData?.value != null)
            LiveFavoriteButton(
              listingId: widget.id,
              available: detail.asData!.value!.status == ListingStatus.active,
            ),
        ],
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ListingErrorView(
          error: error,
          onRetry: () => ref.invalidate(listingDetailProvider(widget.id)),
        ),
        data: (listing) {
          if (listing == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Esta publicación ya no está disponible.'),
              ),
            );
          }
          final own = userId == listing.ownerId;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              for (var index = 0; index < listing.photoPaths.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: ListingPhotoView(path: listing.photoPaths[index]),
                    ),
                  ),
                ),
              Text(
                listing.input.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                formatBolivianos(listing.input.priceCentavos),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Chip(label: Text(listing.input.condition)),
                  Chip(label: Text(listing.input.category.label)),
                  Chip(label: Text(listing.input.city)),
                  if (own) Chip(label: Text(listing.status.label)),
                ],
              ),
              const SizedBox(height: 16),
              Text(listing.input.description),
              const SizedBox(height: 24),
              if (own && listing.status != ListingStatus.sold) ...[
                FilledButton(
                  key: const ValueKey('edit-live-listing'),
                  onPressed: _busy
                      ? null
                      : () => context.push('/listings/${listing.id}/edit'),
                  child: Text(
                    listing.status == ListingStatus.draft
                        ? 'Completar borrador'
                        : 'Editar publicación',
                  ),
                ),
                if (listing.status == ListingStatus.active)
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _change(ListingStatus.paused),
                    child: const Text('Pausar publicación'),
                  ),
                if (listing.status == ListingStatus.paused)
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _change(ListingStatus.active),
                    child: const Text('Reactivar publicación'),
                  ),
                if (listing.status != ListingStatus.draft)
                  TextButton(
                    onPressed: _busy ? null : () => _change(ListingStatus.sold),
                    child: const Text('Marcar como vendido'),
                  ),
              ],
              if (!own &&
                  ref.watch(socialRepositoryProvider) != null &&
                  listing.status == ListingStatus.active)
                FilledButton.icon(
                  key: const ValueKey('contact-seller'),
                  onPressed: _busy ? null : _contact,
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Contactar al vendedor'),
                ),
              if (!own && ref.watch(socialRepositoryProvider) == null)
                const Text(
                  'El contacto entre comprador y vendedor estará disponible al incorporar los mensajes reales.',
                ),
              if (_busy) const Center(child: CircularProgressIndicator()),
              if (_error != null)
                ListingErrorView(
                  error: _error!,
                  onRetry: () {
                    setState(() => _error = null);
                    ref.invalidate(listingDetailProvider(widget.id));
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Las pestañas todavía no conectadas no muestran conversaciones ni favoritos
/// ficticios junto al catálogo real. Permanecen explícitas para la próxima fase.
class UpcomingMarketplaceScreen extends StatelessWidget {
  const UpcomingMarketplaceScreen({
    required this.title,
    required this.description,
    super.key,
  });
  final String title;
  final String description;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(description),
      ),
    ),
  );
}
