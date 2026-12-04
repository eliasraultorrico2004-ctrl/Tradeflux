import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/application/account_providers.dart';
import '../domain/listing_repository.dart';

/// null selecciona explícitamente el prototipo; una caída de red en el modo
/// real nunca lo sustituye silenciosamente por productos ficticios.
final listingRepositoryProvider = Provider<ListingRepository?>((ref) => null);

final ownListingsProvider = FutureProvider.autoDispose<List<Listing>>((
  ref,
) async {
  final session = ref.watch(accountSessionProvider);
  if (session == null) return [];
  return ref.watch(listingRepositoryProvider)!.own();
});

final listingDetailProvider = FutureProvider.autoDispose
    .family<Listing?, String>((ref, id) {
      ref.watch(accountSessionProvider.select((session) => session?.userId));
      return ref.watch(listingRepositoryProvider)!.find(id);
    });

/// La descarga respeta RLS en cada nueva solicitud. autoDispose y la identidad
/// de sesión impiden conservar fotos privadas de otra cuenta en el proveedor.
final listingPhotoProvider = FutureProvider.autoDispose
    .family<Uint8List, String>((ref, path) {
      ref.watch(accountSessionProvider.select((session) => session?.userId));
      return ref.watch(listingRepositoryProvider)!.downloadPhoto(path);
    });

/// Notifica al catálogo sin reconstruir el router cuando cambia un anuncio.
final listingRevisionProvider = NotifierProvider<ListingRevision, int>(
  ListingRevision.new,
);

/// Contador de cambios confirmados que permite refrescar pantallas existentes.
class ListingRevision extends Notifier<int> {
  @override
  int build() => 0;
  void changed() => state++;
}

/// Invalida listas y detalle tras un guardado confirmado por el servidor.
void refreshListings(WidgetRef ref, String id) {
  ref.invalidate(ownListingsProvider);
  ref.invalidate(listingDetailProvider(id));
  ref.read(listingRevisionProvider.notifier).changed();
}
