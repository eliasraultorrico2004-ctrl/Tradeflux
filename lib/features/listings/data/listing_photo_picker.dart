import 'package:image_picker/image_picker.dart';

import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../domain/listing_repository.dart';

/// Aísla el selector nativo para probar cancelación y errores sin abrir galería.
abstract class ListingPhotoPicker {
  Future<ListingPhoto?> pick();
}

/// Usa la galería del sistema y reduce dimensiones antes de leer la foto. No
/// solicita acceso general al almacenamiento ni incorpora captura de cámara.
class SystemListingPhotoPicker implements ListingPhotoPicker {
  @override
  Future<ListingPhoto?> pick() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 80,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    // Revisar tamaño antes de leer protege la memoria en dispositivos pequeños.
    if (await file.length() > ListingPhoto.maxBytes) {
      throw const ListingFailure('Cada foto debe pesar hasta 5 MB.');
    }
    final bytes = await file.readAsBytes();
    final photo = ListingPhoto.fromBytes(const Uuid().v4(), bytes);
    try {
      // Comprobar un fotograma evita publicar un archivo truncado que solo
      // conserve la cabecera de una imagen válida.
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 1600,
        allowUpscaling: false,
      );
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    } catch (_) {
      throw const ListingFailure(
        'No pudimos leer esa fotografía. Elegí otra imagen.',
      );
    }
    return photo;
  }

  /// Android puede destruir la app mientras la galería está abierta. Consumimos
  /// el resultado huérfano, pero no lo adjuntamos a otra cuenta o publicación sin
  /// una selección explícita del titular. El formulario informa si ocurrió.
  static Future<bool> discardLostSelection() async {
    try {
      return !(await ImagePicker().retrieveLostData()).isEmpty;
    } catch (_) {
      return false;
    }
  }
}

final listingPhotoPickerProvider = Provider<ListingPhotoPicker>(
  (ref) => SystemListingPhotoPicker(),
);
final lostPhotoSelectionProvider = Provider<bool>((ref) => false);
