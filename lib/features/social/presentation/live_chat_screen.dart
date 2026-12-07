import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../application/social_providers.dart';
import '../domain/social_repository.dart';
import 'social_widgets.dart';

/// Chat de dos participantes: historial confirmado, páginas anteriores y envío
/// idempotente. Un error conserva texto e ID; nunca se inventa una entrega.
class LiveChatScreen extends ConsumerStatefulWidget {
  const LiveChatScreen({required this.id, required this.userId, super.key});
  final String id;
  final String userId;
  @override
  ConsumerState<LiveChatScreen> createState() => _LiveChatScreenState();
}

class _LiveChatScreenState extends ConsumerState<LiveChatScreen>
    with WidgetsBindingObserver {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  TradeConversation? _conversation;
  List<TradeMessage> _items = [];
  ({String id, String body})? _pending;
  bool _initialLoading = true;
  bool _recentLoading = false;
  bool _olderLoading = false;
  bool _sending = false;
  bool _more = false;
  int _request = 0;
  int _historyEpoch = 0;
  Object? _initialError;
  Object? _historyError;
  String? _sendError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        _conversation != null) {
      _recent();
    }
  }

  Future<void> _initialize() async {
    setState(() {
      _initialLoading = true;
      _initialError = null;
    });
    try {
      final conversation = await ref
          .read(socialRepositoryProvider)!
          .conversation(widget.id);
      if (!mounted) return;
      if (conversation != null && conversation.contains(widget.userId)) {
        setState(() => _conversation = conversation);
        await _recent();
      }
    } catch (error) {
      if (mounted) setState(() => _initialError = error);
    } finally {
      if (mounted) setState(() => _initialLoading = false);
    }
  }

  List<TradeMessage> _merge(Iterable<TradeMessage> values) {
    final unique = {for (final item in values) item.id: item};
    return unique.values.toList()..sort((a, b) {
      final time = b.createdAt.compareTo(a.createdAt);
      return time == 0 ? b.id.compareTo(a.id) : time;
    });
  }

  Future<void> _recent() async {
    final request = ++_request;
    setState(() {
      _recentLoading = true;
      _historyError = null;
    });
    try {
      final rows = await ref
          .read(socialRepositoryProvider)!
          .messages(widget.id);
      if (!mounted || request != _request) return;
      final page = rows.take(50).toList();
      final nearBottom = !_scroll.hasClients || _scroll.offset < 80;
      setState(() {
        final currentIds = _items.map((item) => item.id).toSet();
        // Tras una desconexión larga pueden faltar más de 50 mensajes. Si las
        // páginas no se solapan, reiniciar desde la reciente evita saltar ese
        // hueco al pedir anteriores con un cursor demasiado antiguo.
        final reset =
            _items.isEmpty ||
            (page.isNotEmpty &&
                !page.any((item) => currentIds.contains(item.id)));
        if (reset) {
          _historyEpoch++;
          _items = page;
          _more = rows.length > 50;
        } else {
          _items = _merge([..._items, ...page]);
        }
      });
      if (nearBottom) _bottom();
    } catch (error) {
      if (mounted && request == _request) setState(() => _historyError = error);
    } finally {
      if (mounted && request == _request) {
        setState(() => _recentLoading = false);
      }
    }
  }

  Future<void> _older() async {
    if (_olderLoading || !_more || _items.isEmpty) return;
    final epoch = _historyEpoch;
    final before = _items.last;
    setState(() {
      _olderLoading = true;
      _historyError = null;
    });
    try {
      final rows = await ref
          .read(socialRepositoryProvider)!
          .messages(widget.id, before: before);
      if (!mounted || epoch != _historyEpoch) return;
      setState(() {
        _items = _merge([..._items, ...rows.take(50)]);
        _more = rows.length > 50;
      });
    } catch (error) {
      if (mounted && epoch == _historyEpoch) {
        setState(() => _historyError = error);
      }
    } finally {
      if (mounted) setState(() => _olderLoading = false);
    }
  }

  void _bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  });

  Future<void> _send() async {
    if (_sending) return;
    final body = _pending?.body ?? _text.text.trim();
    if (body.isEmpty || body.runes.length > 1000) {
      setState(() => _sendError = 'Escribí entre 1 y 1000 caracteres.');
      return;
    }
    // La entrada queda bloqueada hasta confirmar el envío o su reintento. Así
    // una entrega incierta nunca reutiliza el ID con otro contenido.
    final pending = _pending ?? (id: const Uuid().v4(), body: body);
    setState(() {
      _pending = pending;
      _sending = true;
      _sendError = null;
    });
    try {
      final sent = await ref
          .read(socialRepositoryProvider)!
          .send(id: pending.id, conversationId: widget.id, body: pending.body);
      if (!mounted) return;
      setState(() {
        _items = _merge([..._items, sent]);
        _pending = null;
        _text.clear();
      });
      ref.invalidate(inboxProvider(widget.userId));
      _bottom();
    } catch (error) {
      if (mounted) setState(() => _sendError = socialError(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = (userId: widget.userId, id: widget.id);
    AsyncValue<int>? connection;
    if (_conversation != null && !_initialLoading) {
      ref.listen(chatChangesProvider(key), (_, value) {
        if (value.asData != null) _recent();
      });
      connection = ref.watch(chatChangesProvider(key));
    }
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    Widget body;
    if (_initialLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_initialError != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(socialError(_initialError!)),
            TextButton(onPressed: _initialize, child: const Text('Reintentar')),
          ],
        ),
      );
    } else if (_conversation == null) {
      body = const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No encontramos una conversación a la que tengas acceso.',
          ),
        ),
      );
    } else {
      final partnerRole = widget.userId == _conversation!.buyerId
          ? 'Vendedor'
          : 'Comprador';
      body = Column(
        children: [
          if (!keyboard)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _conversation!.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          if (connection?.hasError == true && !keyboard)
            LiveConnectionNotice(
              onRetry: () => ref.invalidate(chatChangesProvider(key)),
            ),
          if (_recentLoading) const LinearProgressIndicator(),
          Expanded(
            child: _items.isEmpty && !_recentLoading
                ? Center(
                    child: Text(
                      _historyError == null
                          ? 'Iniciá la conversación con un mensaje.'
                          : 'No pudimos cargar el historial.',
                    ),
                  )
                : ListView.builder(
                    key: const ValueKey('live-message-list'),
                    controller: _scroll,
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: _items.length + (_more ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _items.length) {
                        return TextButton(
                          key: const ValueKey('load-older-messages'),
                          onPressed: _olderLoading ? null : _older,
                          child: Text(
                            _olderLoading
                                ? 'Cargando…'
                                : 'Cargar mensajes anteriores',
                          ),
                        );
                      }
                      final message = _items[index];
                      final own = message.senderId == widget.userId;
                      return Align(
                        alignment: own
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * .85,
                          ),
                          child: Container(
                            key: ValueKey(message.id),
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: own
                                  ? Theme.of(context)
                                        .colorScheme
                                        .primaryContainer
                                  : Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(message.body),
                                const SizedBox(height: 6),
                                Text(
                                  '${own ? 'Vos' : partnerRole} · ${messageDate(context, message.createdAt)}',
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
          if (_historyError != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    socialError(_historyError!),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  TextButton(
                    onPressed: _recent,
                    child: const Text('Actualizar mensajes'),
                  ),
                ],
              ),
            ),
          if (_sendError != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _sendError!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('live-message-input'),
                    controller: _text,
                    enabled: !_sending && _pending == null,
                    minLines: 1,
                    maxLines: keyboard ? 2 : 3,
                    maxLength: 1000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Escribí un mensaje',
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('send-live-message'),
                  tooltip: _pending == null
                      ? 'Enviar mensaje'
                      : 'Reintentar envío',
                  onPressed: _sending ? null : _send,
                  icon: Icon(_pending == null ? Icons.send : Icons.refresh),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Conversación'),
        actions: [
          SocialConnectionIcon(state: connection),
          IconButton(
            tooltip: 'Actualizar mensajes',
            onPressed: _conversation == null ? null : _recent,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(top: false, child: body),
    );
  }
}
