import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/demo/demo_marketplace.dart';
import '../../../core/widgets/empty_state.dart';
import 'product_art.dart';

/// Resuelve un ID estable para que favoritos y publicaciones propias compartan
/// el mismo detalle. Un enlace inexistente muestra un estado recuperable.
class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({required this.productId, super.key});

  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoMarketplaceProvider);
    final product = state.productById(productId);
    if (product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Producto no disponible')),
        body: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'No encontramos esta publicación',
            description: 'Podés seguir explorando otros productos.',
            actionLabel: 'Ir al inicio',
            onAction: () => context.go('/home'),
          ),
        ),
      );
    }
    final favorite = state.favoriteIds.contains(productId);
    final ownProduct = state.ownProductIds.contains(productId);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle del producto'),
        actions: [
          IconButton(
            tooltip: favorite ? 'Quitar de favoritos' : 'Guardar en favoritos',
            onPressed: () => ref
                .read(demoMarketplaceProvider.notifier)
                .toggleFavorite(productId),
            icon: Icon(
              favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: ProductArt(category: product.category),
            ),
          ),
          const SizedBox(height: 24),
          Text(product.category.label),
          const SizedBox(height: 8),
          Text(product.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Text(
            product.formattedPrice,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text(product.condition)),
              Chip(
                avatar: const Icon(Icons.location_on_outlined, size: 18),
                label: Text(product.city),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Descripción', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(product.description),
          const SizedBox(height: 28),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                ownProduct
                    ? 'Esta es tu vista previa. Todavía no es una publicación real.'
                    : 'Publicación de ejemplo. Este producto no está a la venta.',
              ),
            ),
          ),
          if (!ownProduct) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                final started = ref
                    .read(demoMarketplaceProvider.notifier)
                    .startConversation(productId);
                if (started) context.push('/chat/$productId');
              },
              icon: const Icon(Icons.chat_bubble_outline_rounded),
              label: const Text('Abrir chat de ejemplo'),
            ),
          ],
        ],
      ),
    );
  }
}
