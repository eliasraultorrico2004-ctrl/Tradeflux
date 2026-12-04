import 'dart:typed_data';

import '../../catalog/domain/product.dart';

/// Estados del anuncio, distintos de la condición Nuevo/Usado del producto.
enum ListingStatus {
  draft('Borrador'),
  active('Activo'),
  paused('Pausado'),
  sold('Vendido');

  const ListingStatus(this.label);
  final String label;
}

/// Publicación persistente. Las fotografías se identifican por rutas protegidas,
/// nunca por enlaces permanentes que eludan los permisos de Storage.
class Listing {
  Listing({
    required this.id,
    required this.ownerId,
    required this.input,
    required this.status,
    required List<String> photoPaths,
    required this.createdAt,
  }) : photoPaths = List.unmodifiable(photoPaths);
  final String id;
  final String ownerId;
  final ListingInput input;
  final ListingStatus status;
  final List<String> photoPaths;
  final DateTime createdAt;

  factory Listing.fromJson(Map<String, dynamic> row) => Listing(
    id: row['id'] as String,
    ownerId: row['owner_id'] as String,
    input: ListingInput(
      title: row['title'] as String,
      description: row['description'] as String,
      category: ProductCategory.values.byName(row['category'] as String),
      condition: row['condition'] as String,
      priceCentavos: (row['price_centavos'] as num).toInt(),
      city: row['city'] as String,
    ),
    status: ListingStatus.values.byName(row['status'] as String),
    photoPaths: List<String>.from(row['photo_paths'] as List),
    createdAt: DateTime.parse(row['created_at'] as String),
  );
}

/// Datos editables compartidos por el formulario y las comprobaciones de red.
/// Los centavos enteros evitan redondeos al guardar precios en bolivianos.
class ListingInput {
  const ListingInput({
    required this.title,
    required this.description,
    required this.category,
    required this.condition,
    required this.priceCentavos,
    required this.city,
  });
  final String title;
  final String description;
  final ProductCategory category;
  final String condition;
  final int priceCentavos;
  final String city;

  void validate() {
    if (title.trim().length < 3 ||
        title.trim().length > 80 ||
        description.trim().length < 15 ||
        description.trim().length > 1000 ||
        city.trim().length < 2 ||
        city.trim().length > 60 ||
        !['Nuevo', 'Usado'].contains(condition) ||
        priceCentavos < 1 ||
        priceCentavos > 99999999999) {
      throw const ListingFailure(
        'Revisá el título, la descripción, el precio y la ciudad.',
      );
    }
  }

  Map<String, dynamic> toJson() => {
    'title': title.trim(),
    'description': description.trim(),
    'category': category.name,
    'condition': condition,
    'price_centavos': priceCentavos,
    'city': city.trim(),
  };
}

/// Fotografía seleccionada explícitamente. El ID se conserva durante reintentos
/// para que una respuesta perdida no genere otra copia del mismo archivo.
class ListingPhoto {
  ListingPhoto._({
    required this.id,
    required Uint8List bytes,
    required this.extension,
    required this.contentType,
  }) : bytes = Uint8List.fromList(bytes).asUnmodifiableView();
  final String id;
  final Uint8List bytes;
  final String extension;
  final String contentType;
  static const maxBytes = 5 * 1024 * 1024;
  static const maxCount = 3;

  /// Valida firma y tamaño además del nombre; renombrar un archivo no lo vuelve
  /// una imagen. El servidor aplica de nuevo el límite y los MIME permitidos.
  factory ListingPhoto.fromBytes(String id, Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const ListingFailure('Cada foto debe pesar hasta 5 MB.');
    }
    if (bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255) {
      return ListingPhoto._(
        id: id,
        bytes: bytes,
        extension: 'jpg',
        contentType: 'image/jpeg',
      );
    }
    if (bytes.length >= 8 &&
        bytes.take(8).join(',') == '137,80,78,71,13,10,26,10') {
      return ListingPhoto._(
        id: id,
        bytes: bytes,
        extension: 'png',
        contentType: 'image/png',
      );
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
        String.fromCharCodes(bytes.skip(8).take(4)) == 'WEBP') {
      return ListingPhoto._(
        id: id,
        bytes: bytes,
        extension: 'webp',
        contentType: 'image/webp',
      );
    }
    throw const ListingFailure('Elegí una fotografía JPEG, PNG o WebP.');
  }
}

/// Filtros aplicados en el servidor; la paginación recibe un desplazamiento y
/// mantiene orden estable por fecha e ID. Se solicitan 21 filas para mostrar 20.
class ListingQuery {
  const ListingQuery({
    this.text = '',
    this.city = '',
    this.category,
    this.minPrice,
    this.maxPrice,
  });
  final String text;
  final String city;
  final ProductCategory? category;
  final int? minPrice;
  final int? maxPrice;
}

/// Mensaje de negocio apto para la interfaz, sin consultas ni detalles internos.
class ListingFailure implements Exception {
  const ListingFailure(this.message);
  final String message;
}

/// Operaciones reales. El propietario se obtiene de la sesión en el adaptador;
/// las pantallas nunca pueden proporcionar el ID de otra persona al guardar.
abstract class ListingRepository {
  /// Devuelve hasta 21 filas: 20 visibles y una adicional para saber si hay más.
  Future<List<Listing>> search(ListingQuery query, {int offset = 0});

  /// Incluye borradores, pausados y vendidos del titular de la sesión actual.
  Future<List<Listing>> own();

  /// null significa que no existe o que la sesión no tiene permiso de lectura.
  Future<Listing?> find(String id);

  /// Lee bytes con los permisos actuales; no genera una URL pública permanente.
  Future<Uint8List> downloadPhoto(String path);

  /// Guarda con ID estable, sube fotos y activa al finalizar. Un fallo conserva
  /// el borrador o el anuncio previo para reintentar sin afirmar un éxito falso.
  Future<String> save({
    required String id,
    required ListingInput input,
    required List<String> keptPaths,
    required List<ListingPhoto> photos,
  });

  /// Solo el propietario puede pausar, reactivar o declarar vendido un anuncio.
  /// Una venta declarada no verifica pago ni entrega y no se puede reactivar.
  Future<void> changeStatus(String id, ListingStatus status);
}
