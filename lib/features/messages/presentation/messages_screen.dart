import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/demo/demo_marketplace.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/preview_notice.dart';
import '../../catalog/presentation/product_art.dart';

/// Conversaciones ficticias y conversaciones iniciadas desde el detalle.
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoMarketplaceProvider);
    // Los IDs se resuelven contra el catálogo actual: no se muestran enlaces
    // rotos si una futura versión retira una publicación del listado.
    final conversationProducts = state.products
        .where((product) => state.messages.containsKey(product.id))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Tus mensajes')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const PreviewNotice(
              text:
                  'Conversaciones de ejemplo. '
                  'Los mensajes que escribas no se envían a otras personas.',
            ),
            const SizedBox(height: 20),
            if (conversationProducts.isEmpty)
              const EmptyState(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'Todavía no hay conversaciones',
                description: 'Abrí un producto y probá la opción de contacto.',
              ),
            for (final product in conversationProducts) ...[
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: ProductArt(category: product.category),
                    ),
                  ),
                  title: Text(product.title),
                  subtitle: Text(
                    state.messages[product.id]!.isEmpty
                        ? 'Comenzá una conversación de ejemplo'
                        : state.messages[product.id]!.last.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/chat/${product.id}'),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}
