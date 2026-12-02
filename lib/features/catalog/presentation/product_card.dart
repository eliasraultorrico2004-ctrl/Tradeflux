import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/demo/demo_marketplace.dart';
import '../domain/product.dart';
import 'product_art.dart';

/// Tarjeta compartida por Inicio, Favoritos y Mis publicaciones.
class ProductCard extends ConsumerWidget {
  const ProductCard({required this.product, this.wide = false, super.key});
  final Product product;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorite = ref.watch(
      demoMarketplaceProvider.select(
        (state) => state.favoriteIds.contains(product.id),
      ),
    );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      color: Colors.white,
      child: InkWell(
        onTap: () => context.push('/products/${product.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: wide ? 2 : 1.25,
                  child: ProductArt(category: product.category),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: IconButton.filledTonal(
                    key: ValueKey('favorite-${product.id}'),
                    tooltip: favorite
                        ? 'Quitar de favoritos'
                        : 'Guardar en favoritos',
                    isSelected: favorite,
                    onPressed: () => ref
                        .read(demoMarketplaceProvider.notifier)
                        .toggleFavorite(product.id),
                    icon: const Icon(Icons.favorite_border_rounded),
                    selectedIcon: const Icon(Icons.favorite_rounded),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.condition,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    product.title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    product.formattedPrice,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.city,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Filas de altura flexible: con pantalla estrecha o letra grande se utiliza
/// una columna para que los precios y los títulos no se corten.
class ProductGridSliver extends StatelessWidget {
  const ProductGridSliver({required this.products, super.key});
  final List<Product> products;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.crossAxisExtent;
      final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
      final columns = width < 360 || largeText ? 1 : (width >= 840 ? 3 : 2);
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        sliver: SliverList.separated(
          itemCount: (products.length / columns).ceil(),
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, row) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var column = 0; column < columns; column++) ...[
                if (column > 0) const SizedBox(width: 12),
                Expanded(
                  child: row * columns + column < products.length
                      ? ProductCard(
                          product: products[row * columns + column],
                          wide: columns == 1,
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
