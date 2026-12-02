import 'package:material_ui/material_ui.dart';

import '../domain/product.dart';

/// Ilustración local para los productos de ejemplo. Permite comprobar la
/// interfaz sin depender de descargas de imágenes ni fotografías de terceros.
class ProductArt extends StatelessWidget {
  const ProductArt({required this.category, super.key});

  final ProductCategory category;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (category) {
      ProductCategory.technology => (Icons.headphones_rounded, 0xFFE0EDE8),
      ProductCategory.home => (Icons.chair_rounded, 0xFFF0E7D8),
      ProductCategory.clothing => (Icons.checkroom_rounded, 0xFFE7E3F1),
      ProductCategory.sports => (Icons.sports_soccer_rounded, 0xFFE4EAD7),
      ProductCategory.books => (Icons.auto_stories_rounded, 0xFFF3E1D9),
      ProductCategory.games => (Icons.extension_rounded, 0xFFDCE9EF),
    };

    return ColoredBox(
      color: Color(color),
      // La ilustración también se usa en miniaturas de conversaciones; adaptar
      // el icono evita que sus bordes se recorten dentro de un espacio pequeño.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final shortest = constraints.biggest.shortestSide;
          final size = shortest.isFinite
              ? (shortest * .5).clamp(16.0, 64.0).toDouble()
              : 64.0;
          return Center(
            child: Icon(icon, size: size, color: const Color(0xFF315C53)),
          );
        },
      ),
    );
  }
}
