import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/money.dart';
import '../../catalog/domain/product.dart';
import '../application/listing_providers.dart';
import '../domain/listing_repository.dart';
import 'listing_widgets.dart';

/// Catálogo paginado del servidor. Aplicar filtros inicia una consulta nueva;
/// una respuesta anterior nunca puede reemplazar los resultados más recientes.
class LiveCatalogScreen extends ConsumerStatefulWidget {
  const LiveCatalogScreen({super.key});
  @override
  ConsumerState<LiveCatalogScreen> createState() => _LiveCatalogScreenState();
}

class _LiveCatalogScreenState extends ConsumerState<LiveCatalogScreen> {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  final _city = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  ProductCategory? _category;
  ListingQuery _query = const ListingQuery();
  List<Listing> _items = [];
  bool _busy = false;
  bool _more = false;
  Object? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _text.dispose();
    _city.dispose();
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
    if (!reset && _busy) return;
    final request = ++_request;
    setState(() {
      _busy = true;
      _error = null;
      if (reset) _items = [];
    });
    try {
      final rows = await ref
          .read(listingRepositoryProvider)!
          .search(_query, offset: reset ? 0 : _items.length);
      if (!mounted || request != _request) return;
      setState(() {
        _more = rows.length > 20;
        // Se solicitan 21 filas, pero la adicional solo indica otra página.
        final previous = reset ? <Listing>[] : _items;
        final seen = previous.map((item) => item.id).toSet();
        _items = [
          ...previous,
          ...rows.take(20).where((item) => seen.add(item.id)),
        ];
      });
    } catch (error) {
      if (mounted && request == _request) setState(() => _error = error);
    } finally {
      if (mounted && request == _request) setState(() => _busy = false);
    }
  }

  void _apply() {
    if (!_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _query = ListingQuery(
      text: _text.text,
      city: _city.text,
      category: _category,
      minPrice: parseBolivianos(_min.text),
      maxPrice: parseBolivianos(_max.text),
    );
    _load(reset: true);
  }

  String? _priceError(String? value) =>
      value == null || value.trim().isEmpty || parseBolivianos(value) != null
      ? null
      : 'Indicá un precio mayor que cero.';

  @override
  Widget build(BuildContext context) {
    ref.listen(listingRevisionProvider, (_, _) => _load(reset: true));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tradeflux · Bolivia'),
        actions: [
          IconButton(
            tooltip: 'Actualizar catálogo',
            onPressed: () => _load(reset: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(
            key: const ValueKey('live-catalog-scroll'),
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Encontrá tu próximo producto',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              Form(
                key: _form,
                child: Column(
                  children: [
                    TextFormField(
                      key: const ValueKey('live-search'),
                      controller: _text,
                      maxLength: 80,
                      decoration: const InputDecoration(
                        labelText: 'Buscar por título',
                        prefixIcon: Icon(Icons.search),
                      ),
                      textInputAction: TextInputAction.search,
                      onFieldSubmitted: (_) => _apply(),
                    ),
                    ExpansionTile(
                      title: const Text('Categoría, ciudad y precio'),
                      children: [
                        DropdownButtonFormField<ProductCategory>(
                          initialValue: _category,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Categoría',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('Todas'),
                            ),
                            ...ProductCategory.values.map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value.label),
                              ),
                            ),
                          ],
                          onChanged: (value) =>
                              setState(() => _category = value),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey('live-city-filter'),
                          controller: _city,
                          maxLength: 60,
                          decoration: const InputDecoration(
                            labelText: 'Ciudad',
                          ),
                        ),
                        TextFormField(
                          controller: _min,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Precio mínimo (Bs)',
                          ),
                          validator: _priceError,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _max,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Precio máximo (Bs)',
                          ),
                          validator: (value) {
                            final error = _priceError(value);
                            if (error != null) return error;
                            final min = parseBolivianos(_min.text),
                                max = parseBolivianos(value ?? '');
                            return min != null && max != null && min > max
                                ? 'El máximo debe ser mayor o igual al mínimo.'
                                : null;
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                    FilledButton(
                      key: const ValueKey('live-apply-filters'),
                      onPressed: _apply,
                      child: const Text('Buscar productos'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (_error != null)
                ListingErrorView(
                  error: _error!,
                  onRetry: () => _load(reset: _items.isEmpty),
                ),
              if (!_busy && _error == null && _items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Todavía no hay publicaciones que coincidan. Probá otros filtros o publicá el primer producto.',
                  ),
                ),
              ..._items.map(
                (listing) =>
                    ListingTile(key: ValueKey(listing.id), listing: listing),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_more && !_busy && _error == null)
                TextButton(
                  key: const ValueKey('live-load-more'),
                  onPressed: () => _load(reset: false),
                  child: const Text('Cargar más productos'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
