import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../account/application/account_providers.dart';
import '../application/social_providers.dart';
import '../domain/social_repository.dart';

/// Presenta únicamente errores de negocio seguros, nunca detalles internos.
String socialError(Object error) => error is SocialFailure
    ? error.message
    : 'No pudimos completar la operación. Intentá nuevamente.';

/// Corazón compartido: usa estado del titular y espera confirmación del servidor
/// antes de cambiar el icono; los errores no inventan un guardado exitoso.
class LiveFavoriteButton extends ConsumerWidget {
  const LiveFavoriteButton({
    required this.listingId,
    this.available = true,
    super.key,
  });
  final String listingId;
  final bool available;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(accountSessionProvider)?.userId;
    final value = uid == null ? null : ref.watch(favoritesProvider(uid));
    final data = value?.asData?.value;
    final saved = data?.contains(listingId) ?? false;
    final busy = data?.pending.contains(listingId) ?? false;
    return IconButton(
      key: ValueKey('live-favorite-$listingId'),
      tooltip: saved ? 'Quitar de favoritos' : 'Guardar en favoritos',
      icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
      onPressed:
          busy || (!available && !saved) || (uid != null && value!.isLoading)
          ? null
          : () async {
              if (uid == null) {
                context.push(
                  '/auth/login?next=${Uri.encodeComponent('/listings/$listingId')}',
                );
                return;
              }
              if (value!.hasError) {
                ref.invalidate(favoritesProvider(uid));
                return;
              }
              try {
                await ref
                    .read(favoritesProvider(uid).notifier)
                    .setSaved(listingId, !saved);
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(socialError(error))));
                }
              }
            },
    );
  }
}

/// Aviso recuperable de conexión automática; el historial y el envío HTTP siguen
/// teniendo su propio control de errores y la opción de actualizar manualmente.
class LiveConnectionNotice extends StatelessWidget {
  const LiveConnectionNotice({required this.onRetry, super.key});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      children: [
        const Text(
          'Actualización automática interrumpida. Podés actualizar manualmente.',
        ),
        TextButton(
          onPressed: onRetry,
          child: const Text('Reintentar conexión'),
        ),
      ],
    ),
  );
}

/// Fecha y hora del dispositivo, traducidas con las mismas opciones de la app.
String messageDate(BuildContext context, DateTime date) {
  final local = date.toLocal();
  final labels = MaterialLocalizations.of(context);
  return '${labels.formatShortDate(local)} · ${labels.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}

/// Hace visible si la app está recibiendo cambios sin afirmar que el otro
/// participante haya leído los mensajes ni que exista una notificación push.
class SocialConnectionIcon extends StatelessWidget {
  const SocialConnectionIcon({required this.state, super.key});
  final AsyncValue<int>? state;
  @override
  Widget build(BuildContext context) {
    final connected = state?.asData != null;
    final error = state?.hasError ?? false;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Icon(
        connected
            ? Icons.cloud_done_outlined
            : error
            ? Icons.cloud_off_outlined
            : Icons.cloud_sync_outlined,
        semanticLabel: connected
            ? 'Actualización automática conectada'
            : error
            ? 'Actualización automática interrumpida'
            : 'Conectando actualización automática',
      ),
    );
  }
}
