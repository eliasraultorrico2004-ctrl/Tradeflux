import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/demo/demo_marketplace.dart';
import '../../../core/money.dart';
import '../../../core/widgets/preview_notice.dart';
import '../../catalog/domain/product.dart';
import '../../catalog/presentation/product_art.dart';

/// Borrador de publicación que se conserva al cambiar de pestaña.
/// La foto y el guardado son de ejemplo; no suben contenido a un servidor.
class PublishScreen extends ConsumerStatefulWidget {
  const PublishScreen({super.key});

  @override
  ConsumerState<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends ConsumerState<PublishScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _city = TextEditingController();
  ProductCategory? _category;
  String _condition = 'Usado';
  bool _hasPhoto = false;

  @override
  void dispose() {
    for (final controller in [_title, _description, _price, _city]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Valida todos los campos y lleva al primero que necesita corrección.
  /// Solo se borra el borrador después de guardar correctamente la vista previa.
  void _savePreview() {
    final invalidFields = _formKey.currentState!.validateGranularly();
    if (invalidFields.isNotEmpty) {
      Scrollable.ensureVisible(
        invalidFields.first.context,
        duration: const Duration(milliseconds: 250),
        alignment: .15,
      );
      return;
    }
    ref
        .read(demoMarketplaceProvider.notifier)
        .createPreview(
          title: _title.text,
          description: _description.text,
          priceCentavos: parseBolivianos(_price.text)!,
          city: _city.text,
          condition: _condition,
          category: _category!,
          hasExamplePhoto: _hasPhoto,
        );
    FocusScope.of(context).unfocus();
    _formKey.currentState!.reset();
    for (final controller in [_title, _description, _price, _city]) {
      controller.clear();
    }
    setState(() {
      _category = null;
      _condition = 'Usado';
      _hasPhoto = false;
    });
    context.go('/profile/listings');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Vista previa guardada para esta sesión.')),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Prepará tu publicación')),
    // Un único Column mantiene todos los campos registrados en el Form,
    // incluso cuando están fuera de pantalla y se valida desde el botón final.
    body: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PreviewNotice(
                text:
                    'Probá el formulario con datos de ejemplo. '
                    'La publicación se guarda solo durante esta sesión.',
              ),
              const SizedBox(height: 24),
              Text(
                'Fotos del producto',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              FormField<bool>(
                initialValue: false,
                validator: (value) =>
                    value == true ? null : 'Agregá una foto de ejemplo.',
                builder: (field) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_hasPhoto) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          height: 140,
                          child: ProductArt(
                            category: _category ?? ProductCategory.technology,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          setState(() => _hasPhoto = false);
                          field.didChange(false);
                        },
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Quitar foto de ejemplo'),
                      ),
                    ] else
                      OutlinedButton.icon(
                        key: const ValueKey('listing-example-photo'),
                        onPressed: () {
                          setState(() => _hasPhoto = true);
                          field.didChange(true);
                        },
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Agregar foto de ejemplo'),
                      ),
                    if (field.hasError)
                      Text(
                        field.errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('listing-title'),
                controller: _title,
                maxLength: 80,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Título',
                  hintText: 'Ej. Bicicleta de montaña',
                ),
                validator: (value) => (value?.trim().length ?? 0) >= 3
                    ? null
                    : 'Escribí un título de al menos 3 caracteres.',
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<ProductCategory>(
                key: const ValueKey('listing-category'),
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Categoría'),
                items: ProductCategory.values
                    .map(
                      (category) => DropdownMenuItem(
                        value: category,
                        child: Text(category.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _category = value),
                validator: (value) =>
                    value == null ? 'Elegí una categoría.' : null,
              ),
              const SizedBox(height: 20),
              Text(
                'Estado del producto',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                children: [
                  for (final condition in ['Nuevo', 'Usado'])
                    ChoiceChip(
                      label: Text(condition),
                      selected: _condition == condition,
                      onSelected: (_) => setState(() => _condition = condition),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('listing-price'),
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Precio en bolivianos',
                  prefixText: 'Bs ',
                  hintText: 'Ej. 125,50',
                ),
                validator: (value) => parseBolivianos(value ?? '') == null
                    ? 'Ingresá un precio mayor a cero, con hasta dos decimales.'
                    : null,
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('listing-city'),
                controller: _city,
                maxLength: 60,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Ciudad',
                  hintText: 'Ej. Cochabamba',
                  helperText: 'Bolivia · Sin dirección exacta',
                ),
                validator: (value) => (value?.trim().length ?? 0) >= 2
                    ? null
                    : 'Indicá la ciudad del producto.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('listing-description'),
                controller: _description,
                minLines: 3,
                maxLines: 5,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'Descripción',
                  hintText: 'Contá su estado, características y detalles importantes.',
                ),
                validator: (value) => (value?.trim().length ?? 0) >= 15
                    ? null
                    : 'Agregá una descripción de al menos 15 caracteres.',
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const ValueKey('save-listing-preview'),
                onPressed: _savePreview,
                icon: const Icon(Icons.visibility_outlined),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text('Guardar vista previa'),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    ),
  );
}
