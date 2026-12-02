import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/demo/demo_marketplace.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/preview_notice.dart';
import '../../catalog/presentation/product_card.dart';

/// Reúne las publicaciones creadas desde el formulario local de esta sesión.
class MyListingsScreen extends ConsumerWidget {
  const MyListingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoMarketplaceProvider);
    final products = state.products
        .where((product) => state.ownProductIds.contains(product.id))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Mis publicaciones')),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: PreviewNotice(
                  text:
                      'Estas publicaciones son vistas previas '
                      'locales y no se ofrecen a otros usuarios.',
                ),
              ),
            ),
            if (products.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Tu primer producto empieza acá',
                  description:
                      'Completá el formulario para revisar una publicación.',
                  actionLabel: 'Preparar publicación',
                  onAction: () => context.go('/publish'),
                ),
              )
            else
              ProductGridSliver(products: products),
          ],
        ),
      ),
    );
  }
}
