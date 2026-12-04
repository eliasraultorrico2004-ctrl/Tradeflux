import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:tradeflux/features/catalog/domain/product.dart';
import 'package:tradeflux/features/listings/domain/listing_repository.dart';
import 'package:tradeflux/features/listings/data/listing_photo_picker.dart';

/// PNG de un píxel generado para las pruebas, sin archivos de usuarios.
final listingTestPng = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNgaGgAAAGEAQFWjyAjAAAAAElFTkSuQmCC',
  ),
);
const listingTestInput = ListingInput(
  title: 'Bicicleta de prueba',
  description: 'Bicicleta cuidada para probar publicaciones.',
  category: ProductCategory.sports,
  condition: 'Usado',
  priceCentavos: 12550,
  city: 'Tarija',
);

Listing testListing({
  String id = 'listing-a',
  String owner = 'user-a',
  ListingStatus status = ListingStatus.active,
}) => Listing(
  id: id,
  ownerId: owner,
  input: listingTestInput,
  status: status,
  photoPaths: ['$owner/$id/foto.png'],
  createdAt: DateTime.utc(2026, 12, 4),
);

/// Doble de pruebas inyectado desde fuera de lib; no sustituye errores de red en
/// producción ni publica datos ficticios en Supabase.
class FakeListingRepository implements ListingRepository {
  FakeListingRepository(this.userId);
  final String? Function() userId;
  final items = <String, Listing>{};
  final savedIds = <String>[];
  ListingInput? lastInput;
  int searchCalls = 0;
  ListingQuery? lastQuery;
  ListingFailure? nextSaveFailure;
  Future<List<Listing>> Function(ListingQuery, int)? searchHandler;
  Completer<void>? pendingSave;

  @override
  Future<List<Listing>> search(ListingQuery query, {int offset = 0}) async {
    searchCalls++;
    lastQuery = query;
    if (searchHandler != null) return searchHandler!(query, offset);
    return items.values
        .where(
          (item) =>
              item.status == ListingStatus.active &&
              item.input.title.toLowerCase().contains(
                query.text.toLowerCase(),
              ) &&
              item.input.city.toLowerCase().contains(query.city.toLowerCase()),
        )
        .skip(offset)
        .take(21)
        .toList();
  }

  @override
  Future<List<Listing>> own() async =>
      items.values.where((item) => item.ownerId == userId()).toList();
  @override
  Future<Listing?> find(String id) async {
    final item = items[id];
    return item != null &&
            (item.status == ListingStatus.active || item.ownerId == userId())
        ? item
        : null;
  }

  @override
  Future<Uint8List> downloadPhoto(String path) async => listingTestPng;
  @override
  Future<String> save({
    required String id,
    required ListingInput input,
    required List<String> keptPaths,
    required List<ListingPhoto> photos,
  }) async {
    savedIds.add(id);
    lastInput = input;
    await pendingSave?.future;
    final failure = nextSaveFailure;
    nextSaveFailure = null;
    if (failure != null) throw failure;
    items[id] = Listing(
      id: id,
      ownerId: userId()!,
      input: input,
      status: ListingStatus.active,
      photoPaths: [
        ...keptPaths,
        ...photos.map((photo) => '${userId()}/$id/${photo.id}.png'),
      ],
      createdAt: DateTime.utc(2026, 12, 4),
    );
    return id;
  }

  @override
  Future<void> changeStatus(String id, ListingStatus status) async {
    final item = items[id]!;
    items[id] = Listing(
      id: id,
      ownerId: item.ownerId,
      input: item.input,
      status: status,
      photoPaths: item.photoPaths,
      createdAt: item.createdAt,
    );
  }
}

class FakeListingPhotoPicker implements ListingPhotoPicker {
  bool cancelled = false;
  @override
  Future<ListingPhoto?> pick() async => cancelled
      ? null
      : ListingPhoto.fromBytes(
          'photo-${DateTime.now().microsecondsSinceEpoch}',
          listingTestPng,
        );
}
