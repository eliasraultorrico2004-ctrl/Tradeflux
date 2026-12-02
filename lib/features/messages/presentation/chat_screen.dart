import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/demo/demo_marketplace.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/preview_notice.dart';

/// Permite ensayar un mensaje local para una publicación, sin simular que se
/// envió a una persona real. El borrador y el scroll pertenecen a esta pantalla.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({required this.productId, super.key});
  final String productId;
  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _message = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final sent = ref
        .read(demoMarketplaceProvider.notifier)
        .sendMessage(widget.productId, _message.text);
    if (!sent) return;
    _message.clear();
    setState(() {});
    // La lista debe reconstruirse antes de consultar su nueva altura.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(demoMarketplaceProvider);
    final product = state.productById(widget.productId);
    final ownProduct = state.ownProductIds.contains(widget.productId);
    if (product == null || ownProduct) {
      return Scaffold(
        appBar: AppBar(title: const Text('Conversación')),
        body: const SingleChildScrollView(
          child: EmptyState(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Esta conversación no está disponible',
            description:
                'Elegí una publicación de otro vendedor para probar el chat.',
          ),
        ),
      );
    }
    final messages = state.messages[widget.productId] ?? [];
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Conversación')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Al abrir el teclado se priorizan el historial y el campo de mensaje.
            if (!keyboardOpen) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: PreviewNotice(
                  text:
                      'Chat de ejemplo: los mensajes quedan '
                      'en esta sesión y no se envían a nadie.',
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Text(
                  '${product.title} · ${product.formattedPrice}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                itemCount: messages.length + (messages.isEmpty ? 1 : 0),
                itemBuilder: (context, index) {
                  if (messages.isEmpty) {
                    return const EmptyState(
                      icon: Icons.waving_hand_outlined,
                      title: 'Empezá con un saludo',
                      description: 'Podés consultar el estado o la entrega del producto.',
                    );
                  }
                  final message = messages[index];
                  return Align(
                    alignment: message.isFromMe
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: .86,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: message.isFromMe
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(message.text),
                            const SizedBox(height: 6),
                            Text(
                              TimeOfDay.fromDateTime(message.sentAt)
                                  .format(context),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('chat-message'),
                      controller: _message,
                      minLines: 1,
                      maxLines: 3,
                      maxLength: 1000,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Escribí un mensaje',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const ValueKey('send-demo-message'),
                    tooltip: 'Enviar mensaje de ejemplo',
                    onPressed: _message.text.trim().isEmpty ? null : _send,
                    icon: const Icon(Icons.send_rounded),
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
