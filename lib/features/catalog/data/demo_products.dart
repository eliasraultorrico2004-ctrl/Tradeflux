import '../domain/product.dart';

/// Publicaciones ficticias para validar la interfaz antes de conectar datos.
/// Ninguna representa una oferta real ni permite contactar a un vendedor.
const demoProducts = [
  Product(
    id: 'demo-headphones',
    title: 'Audífonos inalámbricos',
    description:
        'Audífonos con estuche de carga. Un ejemplo para explorar '
        'cómo se verá una publicación con su descripción y precio.',
    priceCentavos: 18000,
    city: 'La Paz',
    condition: 'Nuevo',
    category: ProductCategory.technology,
  ),
  Product(
    id: 'demo-chair',
    title: 'Silla de escritorio',
    description:
        'Silla para un espacio de estudio o trabajo. Publicación '
        'ficticia para probar la navegación entre catálogo y detalle.',
    priceCentavos: 35000,
    city: 'Santa Cruz',
    condition: 'Usado',
    category: ProductCategory.home,
  ),
  Product(
    id: 'demo-jacket',
    title: 'Chaqueta de mezclilla',
    description:
        'Chaqueta de uso diario. Este producto forma parte del '
        'catálogo de ejemplo y no está disponible para comprar.',
    priceCentavos: 12000,
    city: 'Cochabamba',
    condition: 'Usado',
    category: ProductCategory.clothing,
  ),
  Product(
    id: 'demo-ball',
    title: 'Balón de fútbol',
    description:
        'Balón para actividades deportivas. Ejemplo de una '
        'publicación clasificada en la categoría Deportes.',
    priceCentavos: 9000,
    city: 'El Alto',
    condition: 'Nuevo',
    category: ProductCategory.sports,
  ),
  Product(
    id: 'demo-books',
    title: 'Colección de novelas',
    description:
        'Una colección para renovar tus lecturas. Los datos son '
        'ficticios y permiten comprobar la búsqueda de productos.',
    priceCentavos: 7500,
    city: 'Sucre',
    condition: 'Usado',
    category: ProductCategory.books,
  ),
  Product(
    id: 'demo-game',
    title: 'Juego de mesa familiar',
    description:
        'Juego de mesa para compartir. Publicación de ejemplo '
        'para la categoría Juegos y pasatiempos.',
    priceCentavos: 14000,
    city: 'Tarija',
    condition: 'Nuevo',
    category: ProductCategory.games,
  ),
];
