# Fase 1 de navegación y prototipo de Tradeflux

El prototipo permite recorrer las cinco secciones del marketplace en Android y ensayar sus acciones con datos de ejemplo. Los cambios se conservan durante la sesión de prueba y se reinician al cerrar o reiniciar la aplicación.

Estado: prototipo implementado, análisis sin problemas y diez pruebas automatizadas aprobadas. La navegación, el formulario con teclado, la conservación del borrador, el perfil y los estados de Favoritos y Mensajes se comprobaron en Android. El diseño visual es una propuesta para revisar antes de conectar cuentas y datos reales.

## Navegación principal

| Sección | Recorrido disponible |
| --- | --- |
| Inicio | Buscar por producto o ciudad, filtrar por categoría, guardar favoritos y abrir el detalle. |
| Favoritos | Consultar los productos marcados, abrirlos y quitar una selección; el estado vacío permite volver a explorar. |
| Publicar | Completar un borrador, agregar una ilustración de ejemplo y guardar una vista previa local. |
| Mensajes | Abrir conversaciones de ejemplo y escribir mensajes que quedan únicamente en la sesión. |
| Perfil | Editar nombre visible y ciudad de ejemplo, consultar favoritos y acceder a las publicaciones propias. |

Cada pestaña mantiene su propio navegador. Cambiar de sección conserva la búsqueda y el borrador. Los detalles y el chat se abren sobre la navegación principal; Atrás regresa al origen. Al abrir el teclado se oculta la barra inferior para dar espacio al contenido.

## Formulario de publicación

La vista previa solicita una ilustración de ejemplo, título, categoría, estado Nuevo o Usado, precio en bolivianos, ciudad y descripción. El título requiere al menos tres caracteres, la ciudad dos y la descripción quince. El precio debe ser mayor que cero y puede incluir hasta dos decimales, escritos con punto o coma.

Al guardar, la aplicación valida todos los campos, lleva al primer error si falta algo y agrega el producto a Mis publicaciones y al catálogo de esta sesión. El formulario se limpia únicamente después de un guardado correcto. Las publicaciones propias no permiten iniciar un chat consigo mismo.

Las cantidades se almacenan como centavos enteros para evitar errores de redondeo. La vista previa admite hasta nueve dígitos enteros; ese límite técnico deberá revisarse junto con las reglas definitivas del producto.

## Estado compartido y rutas

Riverpod mantiene una instantánea inmutable de productos, favoritos, publicaciones propias, perfil y mensajes. Las acciones se centralizan en `lib/core/demo/demo_marketplace.dart`; las pantallas observan ese estado y no modifican las listas directamente.

go_router mantiene una rama por pestaña mediante StatefulShellRoute. El router no se recrea cuando cambia un favorito o un mensaje. El detalle resuelve un ID de producto y muestra una salida recuperable si el enlace es inválido.

## Recorridos para revisar en el emulador

1. Marcar el corazón de un producto en Inicio, abrir Favoritos y quitarlo desde el detalle.
2. Escribir un título en Publicar, cambiar a Perfil y volver para comprobar que se conserva el borrador.
3. Intentar guardar un formulario incompleto y corregir el primer campo señalado.
4. Completar los datos con un precio como 125,50, guardar la vista previa y abrirla desde Mis publicaciones.
5. Editar el perfil de ejemplo y comprobar que los cambios se mantienen al cambiar de pestaña.
6. Abrir la conversación de la silla desde Mensajes y escribir un mensaje de prueba.
7. Abrir el chat desde el detalle de un producto de otro vendedor de ejemplo.

## Verificación automatizada

`flutter analyze` pasó sin problemas. Las diez pruebas de `flutter test --concurrency=1` comprueban los recorridos principales, precios con centavos y validaciones, teclado abierto y una pantalla de 320 por 700 con letra ampliada.

Los controladores de texto se liberan al cerrar sus pantallas. El formulario usa un único contenido desplazable para mantener todos sus campos registrados durante la validación. La cuadrícula cambia a una columna con poco ancho o letra grande.

## Trabajo pendiente antes de datos reales

- Revisar el diseño y los campos con el usuario.
- Concretar las reglas pendientes de la fase 0 y la ciudad piloto antes de la beta.
- Reemplazar los ejemplos por publicaciones persistentes y carga real de fotografías en la fase correspondiente.
- Conectar conversaciones privadas y notificaciones cuando existan cuentas reales y sus reglas de acceso.

La vista previa no crea cuentas ni publica productos para otras personas. Los mensajes no salen del dispositivo y las ilustraciones no son fotografías subidas por el usuario.

La configuración de correo y los recorridos de cuentas se completaron y verificaron posteriormente en la [fase 2](fase-2.md).
