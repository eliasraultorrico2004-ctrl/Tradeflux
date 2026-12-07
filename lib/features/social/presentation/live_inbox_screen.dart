import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../application/social_providers.dart';
import 'social_widgets.dart';

/// Bandeja privada con cambios en vivo y recarga al volver al primer plano.
/// El título del anuncio identifica la conversación sin publicar perfiles ajenos.
class LiveInboxScreen extends ConsumerStatefulWidget {
  const LiveInboxScreen({required this.userId, super.key});
  final String userId;
  @override
  ConsumerState<LiveInboxScreen> createState() => _LiveInboxScreenState();
}

class _LiveInboxScreenState extends ConsumerState<LiveInboxScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.invalidate(inboxProvider(widget.userId));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(inboxChangesProvider(widget.userId), (_, value) {
      if (value.asData != null) ref.invalidate(inboxProvider(widget.userId));
    });
    final connection = ref.watch(inboxChangesProvider(widget.userId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mensajes'),
        actions: [
          SocialConnectionIcon(state: connection),
          IconButton(
            tooltip: 'Actualizar conversaciones',
            onPressed: () => ref.invalidate(inboxProvider(widget.userId)),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (connection.hasError)
            LiveConnectionNotice(
              onRetry: () =>
                  ref.invalidate(inboxChangesProvider(widget.userId)),
            ),
          Expanded(
            child: ref
                .watch(inboxProvider(widget.userId))
                .when(
                  data: (items) => RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(inboxProvider(widget.userId));
                      try {
                        await ref.read(inboxProvider(widget.userId).future);
                      } catch (_) {
                        /* El proveedor muestra el error y permite reintentar. */
                      }
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      children: [
                        if (items.isEmpty)
                          const Text(
                            'Todavía no tenés conversaciones. Abrí un producto de otro vendedor y elegí Contactar al vendedor.',
                          ),
                        ...items.map(
                          (item) => Card(
                            child: InkWell(
                              onTap: () =>
                                  context.push('/conversations/${item.id}'),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      item.lastBody ?? 'Conversación iniciada',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      messageDate(context, item.activityAt),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (items.length == 100)
                          const Text(
                            'Se muestran tus últimas 100 conversaciones.',
                          ),
                      ],
                    ),
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(socialError(error)),
                          TextButton(
                            onPressed: () =>
                                ref.invalidate(inboxProvider(widget.userId)),
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ),
        ],
      ),
    );
  }
}
