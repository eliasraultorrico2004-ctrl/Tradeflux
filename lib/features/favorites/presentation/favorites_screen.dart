import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/demo/demo_marketplace.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/preview_notice.dart';
import '../../catalog/presentation/product_card.dart';

/// Refleja los mismos favoritos que se marcan en catálogo y detalle.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoMarketplaceProvider);
    final favorites = state.products
        .where((product) => state.favoriteIds.contains(product.id))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Tus favoritos')),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: PreviewNotice(),
              ),
            ),
            if (favorites.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.favorite_border_rounded,
                  title: 'Guardá lo que te gusta',
                  description:
                      'Tocá el corazón de un producto para encontrarlo acá.',
                  actionLabel: 'Explorar productos',
                  onAction: () => context.go('/home'),
                ),
              )
            else
              ProductGridSliver(products: favorites),
          ],
        ),
      ),
    );
  }
}
