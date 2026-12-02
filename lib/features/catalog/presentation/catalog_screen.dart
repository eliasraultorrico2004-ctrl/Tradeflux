import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/demo/demo_marketplace.dart';
import '../domain/product.dart';
import 'product_card.dart';

/// Primer recorrido de Tradeflux: explorar, filtrar y abrir una publicación.
/// Los filtros son locales; todavía no existe una sesión ni datos persistentes.
class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  ProductCategory? _selectedCategory;
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Aplica ambos filtros a la lista original para que cambiar de categoría
  /// nunca elimine productos del catálogo ni ignore el texto de búsqueda.
  List<Product> get _visibleProducts {
    final query = _query.trim().toLowerCase();
    return ref.watch(demoMarketplaceProvider).products.where((product) {
      final matchesCategory =
          _selectedCategory == null || product.category == _selectedCategory;
      final searchableText = '${product.title} ${product.city}'.toLowerCase();
      return matchesCategory && searchableText.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final products = _visibleProducts;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'tradeflux',
          style: TextStyle(fontWeight: FontWeight.w800, color: colors.primary),
        ),
        actions: const [
          Icon(Icons.location_on_outlined, size: 18),
          SizedBox(width: 4),
          Text('Bolivia'),
          SizedBox(width: 20),
        ],
      ),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              sliver: SliverList.list(
                children: [
                  Text(
                    'Comprá y vendé\nen Bolivia.',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('Nuevos hallazgos. Nuevas oportunidades.'),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Buscar productos o ciudades',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpiar búsqueda',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Explorá categorías',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('Todas'),
                        selected: _selectedCategory == null,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                    ),
                    for (final category in ProductCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(category.label),
                          selected: _selectedCategory == category,
                          onSelected: (selected) => setState(() {
                            _selectedCategory = selected ? category : null;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              sliver: SliverList.list(
                children: [
                  const Text('Vista previa · publicaciones de ejemplo'),
                  const SizedBox(height: 12),
                  Text(
                    products.length == 1
                        ? '1 producto para explorar'
                        : '${products.length} productos para explorar',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ),
            if (products.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No encontramos productos. Probá con otra búsqueda '
                    'o categoría.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ProductGridSliver(products: products),
          ],
        ),
      ),
    );
  }
}
