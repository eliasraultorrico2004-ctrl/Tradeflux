import '../../../core/money.dart';

/// Categorías acordadas para la primera versión del marketplace.
/// El valor de dominio se mantiene separado de los iconos de la interfaz.
enum ProductCategory {
  technology('Tecnología'),
  home('Hogar'),
  clothing('Ropa y accesorios'),
  sports('Deportes'),
  books('Libros y estudio'),
  games('Juegos y pasatiempos');

  const ProductCategory(this.label);

  final String label;
}

/// Información mínima compartida entre catálogo, favoritos y detalle.
/// El importe se guarda en centavos para evitar errores de coma flotante.
class Product {
  const Product({
    required this.id,
    required this.title,
    required this.description,
    required this.priceCentavos,
    required this.city,
    required this.condition,
    required this.category,
  });

  final String id;
  final String title;
  final String description;
  final int priceCentavos;
  final String city;
  final String condition;
  final ProductCategory category;

  String get formattedPrice => formatBolivianos(priceCentavos);
}
