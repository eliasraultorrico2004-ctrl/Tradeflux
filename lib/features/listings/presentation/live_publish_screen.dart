import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/money.dart';
import '../../account/application/account_providers.dart';
import '../../catalog/domain/product.dart';
import '../application/listing_providers.dart';
import '../data/listing_photo_picker.dart';
import '../domain/listing_repository.dart';
import 'listing_widgets.dart';

/// Un único formulario sirve para crear y editar. El ID se mantiene al fallar
/// para reintentar la misma publicación y recuperar sus subidas ya realizadas.
class LivePublishScreen extends ConsumerStatefulWidget {
  const LivePublishScreen({this.listingId, super.key});
  final String? listingId;
  @override
  ConsumerState<LivePublishScreen> createState() => _LivePublishScreenState();
}

class _LivePublishScreenState extends ConsumerState<LivePublishScreen> {
  final _form = GlobalKey<FormState>();
  final _photosAnchor = GlobalKey();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _city = TextEditingController();
  late String _id = widget.listingId ?? const Uuid().v4();
  ProductCategory _category = ProductCategory.technology;
  String _condition = 'Usado';
  List<String> _paths = [];
  List<ListingPhoto> _photos = [];
  bool _loading = false;
  bool _busy = false;
  bool _picking = false;
  bool _saveAttempted = false;
  Object? _error;
  bool _editable = true;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    if (widget.listingId != null) _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final listing = await ref.read(listingRepositoryProvider)!.find(_id);
      if (!mounted) return;
      if (listing == null ||
          listing.ownerId != ref.read(accountSessionProvider)?.userId ||
          listing.status == ListingStatus.sold) {
        setState(() => _editable = false);
        return;
      }
      _title.text = listing.input.title;
      _description.text = listing.input.description;
      _city.text = listing.input.city;
      _price.text =
          '${listing.input.priceCentavos ~/ 100},${(listing.input.priceCentavos % 100).toString().padLeft(2, '0')}';
      setState(() {
        _category = listing.input.category;
        _condition = listing.input.condition;
        _paths = [...listing.photoPaths];
        _paused = listing.status == ListingStatus.paused;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pick() async {
    if (_busy ||
        _picking ||
        _paths.length + _photos.length >= ListingPhoto.maxCount) {
      return;
    }
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final photo = await ref.read(listingPhotoPickerProvider).pick();
      if (mounted && photo != null) {
        setState(() => _photos = [..._photos, photo]);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ListingFailure
              ? error
              : const ListingFailure(
                  'No pudimos abrir la galería. Volvé a intentar.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (_busy || _picking) return;
    setState(() => _saveAttempted = true);
    final invalid = _form.currentState!.validateGranularly();
    // El botón puede estar muy lejos del primer error, especialmente con el
    // teclado abierto. Orientar a la persona evita un guardado que parece inerte.
    if (_paths.isEmpty && _photos.isEmpty) {
      await Scrollable.ensureVisible(
        _photosAnchor.currentContext!,
        duration: const Duration(milliseconds: 250),
      );
      return;
    }
    if (invalid.isNotEmpty) {
      await Scrollable.ensureVisible(
        invalid.first.context,
        duration: const Duration(milliseconds: 250),
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final id = _id;
    try {
      await ref
          .read(listingRepositoryProvider)!
          .save(
            id: id,
            input: ListingInput(
              title: _title.text,
              description: _description.text,
              category: _category,
              condition: _condition,
              priceCentavos: parseBolivianos(_price.text)!,
              city: _city.text,
            ),
            keptPaths: [..._paths],
            photos: [..._photos],
          );
      if (!mounted) return;
      refreshListings(ref, id);
      // La pestaña mantiene su widget al salir. Limpiarla solo tras el éxito
      // evita duplicar el anuncio y preserva el borrador cuando hay un error.
      if (widget.listingId == null) {
        _title.clear();
        _description.clear();
        _price.clear();
        _city.clear();
        setState(() {
          _id = const Uuid().v4();
          _photos = [];
          _paths = [];
          _saveAttempted = false;
        });
      }
      context.go('/profile/listings');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _paused
                ? 'Cambios guardados. El anuncio sigue pausado.'
                : 'Publicación guardada.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        // Consultar Mis publicaciones permite recuperar el borrador después de
        // reiniciar la app; el error no convierte el anuncio en un éxito falso.
        ref.invalidate(ownListingsProvider);
        setState(() => _error = error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _length(String? value, int min, int max) {
    final length = value?.trim().length ?? 0;
    return length >= min && length <= max
        ? null
        : 'Escribí entre $min y $max caracteres.';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cargando publicación')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (!_editable) {
      return Scaffold(
        appBar: AppBar(title: const Text('Publicación no editable')),
        body: const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'La publicación no existe, ya está vendida o pertenece a otra cuenta.',
          ),
        ),
      );
    }
    if (widget.listingId != null && _error != null && _title.text.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Editar publicación')),
        body: ListingErrorView(error: _error!, onRetry: _load),
      );
    }
    final disabled = _busy || _picking;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.listingId == null
                ? 'Publicar un producto'
                : 'Editar publicación',
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Las publicaciones guardadas son visibles para otras personas mientras estén activas.',
                  ),
                  const SizedBox(height: 16),
                  if (ref.watch(lostPhotoSelectionProvider))
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Android reinició la app durante una selección anterior. Volvé a elegir las fotos para esta publicación.',
                      ),
                    ),
                  Text(
                    'Fotografías · ${_paths.length + _photos.length}/3',
                    key: _photosAnchor,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Text(
                    'JPEG, PNG o WebP, hasta 5 MB cada una. La primera será la portada.',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final path in _paths)
                        _PhotoPreview(
                          onRemove: disabled
                              ? null
                              : () => setState(
                                  () => _paths = [..._paths]..remove(path),
                                ),
                          child: ListingPhotoView(path: path),
                        ),
                      for (final photo in _photos)
                        _PhotoPreview(
                          onRemove: disabled
                              ? null
                              : () => setState(
                                  () => _photos = [..._photos]..remove(photo),
                                ),
                          child: Image.memory(
                            photo.bytes,
                            fit: BoxFit.cover,
                            cacheWidth: 300,
                            errorBuilder: (_, _, _) =>
                                const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                    ],
                  ),
                  if (_saveAttempted && _paths.isEmpty && _photos.isEmpty)
                    Text(
                      'Agregá al menos una fotografía.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  OutlinedButton.icon(
                    key: const ValueKey('pick-listing-photo'),
                    onPressed: disabled || _paths.length + _photos.length >= 3
                        ? null
                        : _pick,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(
                      _picking ? 'Abriendo galería…' : 'Agregar fotografía',
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    key: const ValueKey('live-listing-title'),
                    controller: _title,
                    enabled: !disabled,
                    maxLength: 80,
                    decoration: const InputDecoration(labelText: 'Título'),
                    textInputAction: TextInputAction.next,
                    validator: (value) => _length(value, 3, 80),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<ProductCategory>(
                    key: ValueKey('category-$_id'),
                    initialValue: _category,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: ProductCategory.values
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value.label),
                          ),
                        )
                        .toList(),
                    onChanged: disabled
                        ? null
                        : (value) => setState(() => _category = value!),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    children: [
                      for (final value in ['Nuevo', 'Usado'])
                        ChoiceChip(
                          label: Text(value),
                          selected: _condition == value,
                          onSelected: disabled
                              ? null
                              : (_) => setState(() => _condition = value),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('live-listing-price'),
                    controller: _price,
                    enabled: !disabled,
                    decoration: const InputDecoration(
                      labelText: 'Precio en bolivianos (Bs)',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) => parseBolivianos(value ?? '') == null
                        ? 'Indicá un precio mayor que cero, con hasta dos decimales.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('live-listing-city'),
                    controller: _city,
                    enabled: !disabled,
                    maxLength: 60,
                    decoration: const InputDecoration(
                      labelText: 'Ciudad de Bolivia',
                    ),
                    textCapitalization: TextCapitalization.words,
                    validator: (value) => _length(value, 2, 60),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('live-listing-description'),
                    controller: _description,
                    enabled: !disabled,
                    maxLength: 1000,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(labelText: 'Descripción'),
                    validator: (value) => _length(value, 15, 1000),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error is ListingFailure
                            ? (_error as ListingFailure).message
                            : 'No pudimos guardar. Revisá la conexión y volvé a intentar.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => context.go('/profile/listings'),
                      child: const Text('Ver mis publicaciones y borradores'),
                    ),
                  ],
                  FilledButton(
                    key: const ValueKey('save-live-listing'),
                    onPressed: disabled ? null : _save,
                    child: Text(
                      _busy
                          ? 'Guardando y subiendo fotografías…'
                          : _paused
                          ? 'Guardar cambios sin reactivar'
                          : 'Guardar publicación',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.child, required this.onRemove});
  final Widget child;
  final VoidCallback? onRemove;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 112,
    height: 136,
    child: Column(
      children: [
        Expanded(
          child: SizedBox(
            width: 112,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: child,
            ),
          ),
        ),
        TextButton(onPressed: onRemove, child: const Text('Quitar foto')),
      ],
    ),
  );
}
