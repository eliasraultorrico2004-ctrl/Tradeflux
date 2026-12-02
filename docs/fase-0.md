# Fase 0 de Tradeflux

Tradeflux conectará compradores y vendedores de productos físicos nuevos y usados en Bolivia, con precios en bolivianos. El comprador contactará al vendedor y ambos acordarán el pago y la entrega.

Estado: decisiones base confirmadas. El usuario aceptó Android como primera plataforma, cobertura para Bolivia con filtros por ciudad, una beta gratuita concentrada en una ciudad y las seis categorías iniciales. La ciudad piloto se elegirá antes de convocar a los participantes; el detalle del alcance servirá de base para el diseño de la fase 1.

## Decisiones confirmadas

| Decisión | Definición |
| --- | --- |
| Nombre | Tradeflux |
| Tipo de proyecto | Marketplace |
| Productos | Productos físicos nuevos y usados |
| País | Bolivia |
| Moneda | Bolivianos |
| Forma de compra | El comprador contacta al vendedor y ambos acuerdan el pago y la entrega |
| Plataforma de lanzamiento | Android primero; web en una etapa posterior |
| Cobertura | Bolivia con filtros por ciudad; participantes de la beta concentrados en una ciudad piloto |
| Modelo de ingresos inicial | Publicación gratuita durante la beta |
| Categorías iniciales | Tecnología, hogar, ropa y accesorios, deportes, libros y estudio, juegos y pasatiempos |
| Primera prueba | Entre 5 y 10 participantes para evaluar la publicación, búsqueda y contacto sin ayuda |
| Tecnología de la aplicación | Flutter y Dart |
| Entorno de desarrollo | VS Code |
| Prioridad de implementación | Código comprensible con comentarios explicativos en español |
| Fase actual | Definición del producto antes de programar la aplicación |

## Objetivo de la primera versión

Permitir que compradores y vendedores completen el recorrido de publicación, descubrimiento y contacto. El MVP es la primera versión que reúne las funciones necesarias para validar ese recorrido con usuarios reales.

La hipótesis a validar es que los usuarios encuentran productos de acuerdo a su interés y contactan a sus vendedores. Una conversación iniciada indica interés; no demuestra por sí sola que se haya realizado una venta.

## Decisiones de producto pendientes

| Decisión | Propuesta inicial | Efecto sobre el producto |
| --- | --- | --- |
| Ciudad piloto | La ciudad donde se puedan reunir compradores y vendedores para probar | Se concretará antes de convocar la beta; no impide preparar la aplicación para Bolivia. |
| Identidad pública del vendedor | Nombre visible, avatar y ciudad | El correo de acceso y la ubicación exacta no se muestran en el perfil público. |
| Inicio de sesión | Correo y contraseña para el primer recorrido | Otros proveedores de acceso se evaluarán según las necesidades de los usuarios. |

## Usuarios y responsabilidades propuestos

| Usuario | Acciones principales |
| --- | --- |
| Visitante | Explorar publicaciones activas, buscar, filtrar y consultar un producto y el perfil público de su vendedor. |
| Persona registrada | Guardar favoritos, contactar vendedores, publicar productos y gestionar sus propias publicaciones. Una misma cuenta puede comprar y vender. |
| Administrador | Revisar reportes, retirar publicaciones y restringir cuentas cuando corresponda, dejando un motivo registrado. |

## Alcance propuesto del MVP

| Área | Funciones incluidas | Criterio de aceptación |
| --- | --- | --- |
| Cuenta | Registro, acceso, cierre de sesión y recuperación de contraseña | Una persona puede crear su cuenta, volver a entrar y recuperar el acceso. |
| Perfil | Nombre visible, avatar, ciudad y publicaciones activas | El visitante ve información pública; el titular puede editar su perfil. |
| Publicaciones | Crear y editar título, descripción, categoría, estado del producto, precio, moneda, ciudad y fotografías | Una publicación válida aparece en el catálogo y solo su propietario puede editarla o marcarla como vendida. |
| Catálogo | Listado paginado, búsqueda por texto y filtros por categoría, precio y ciudad | Los filtros se pueden combinar y existe una explicación clara cuando no hay resultados. |
| Detalle | Fotografías, descripción, precio, estado del anuncio y vendedor | El comprador encuentra los datos necesarios y puede iniciar el contacto si el anuncio está activo. |
| Favoritos | Guardar y quitar publicaciones | Los favoritos se conservan al volver a iniciar sesión. |
| Chat | Conversación privada de texto asociada a una publicación | Solo sus participantes pueden consultar y enviar mensajes; cada mensaje identifica autor y fecha. |
| Moderación | Reportar publicaciones o usuarios, bloquear contactos y revisar reportes | El bloqueo impide nuevos mensajes entre las cuentas; el administrador puede atender un reporte y registrar la resolución. |

El propietario podrá pausar una publicación para retirarla temporalmente del catálogo y marcarla como vendida al cerrar un acuerdo. El historial de conversación seguirá disponible para sus participantes, sujeto a la política de retención que se defina antes de la beta.

## Categorías iniciales confirmadas

Las seis categorías iniciales aceptadas por el usuario son tecnología, hogar, ropa y accesorios, deportes, libros y estudio, y juegos y pasatiempos. Cada publicación tendrá una categoría principal. Las subdivisiones se incorporarán según los productos que se publiquen.

## Pantallas previstas para el MVP

| Grupo | Pantallas |
| --- | --- |
| Explorar | Inicio con catálogo, resultados y filtros, detalle de producto y perfil público del vendedor. |
| Acceder | Registro, inicio de sesión y recuperación de contraseña. |
| Publicar | Formulario de publicación, edición y lista de mis publicaciones. |
| Contactar | Lista de conversaciones, conversación de una publicación y favoritos. |
| Gestionar cuenta | Mi perfil, ajustes y cuentas bloqueadas. |
| Moderar | Formulario de reporte, lista de reportes y detalle de resolución para el administrador. |

Estas pantallas servirán de base para el prototipo de la fase 1. Los filtros y los reportes podrán presentarse como paneles dentro de una pantalla si el diseño lo permite.

## Funciones para después del MVP propuesto

- Pagos dentro de la aplicación, pedidos, comisiones y reembolsos.
- Integración de envíos y seguimiento de entregas.
- Reseñas vinculadas a operaciones verificadas.
- Anuncios destacados y suscripciones para vendedores.
- Recomendaciones personalizadas y búsqueda avanzada.
- Varias monedas y expansión a nuevos mercados.

El modelo confirmado permite acordar el pago y la entrega entre usuarios. Si más adelante se incorpora compra dentro de Tradeflux, se deberá definir una fase específica para pagos y pedidos.

## Recorridos principales

### Publicar un producto

1. La persona crea una cuenta o inicia sesión.
2. Completa los datos del producto y añade fotografías.
3. Revisa los datos y publica el anuncio.
4. El producto aparece en el catálogo de publicaciones activas.
5. El vendedor recibe conversaciones de interesados y puede pausar, editar o marcar el anuncio como vendido.

### Encontrar un producto y contactar al vendedor

1. El visitante explora el catálogo y aplica filtros.
2. Abre el detalle de una publicación activa.
3. Si desea guardarla o contactar al vendedor, inicia sesión conservando el producto que estaba consultando.
4. Envía un mensaje desde la publicación.
5. Ambos acuerdan el pago y la entrega.

### Atender un reporte

1. Una persona registrada reporta una publicación o una cuenta e indica el motivo.
2. El administrador consulta el reporte y la información necesaria para evaluarlo.
3. Decide mantener o retirar la publicación, o restringir la cuenta según las reglas de la plataforma.
4. Se registra el motivo de la resolución.

## Reglas de negocio propuestas

- Solo las publicaciones activas aparecen en el catálogo público.
- Una publicación necesita título, descripción, categoría, precio mayor que cero en bolivianos, ciudad y al menos una fotografía para activarse.
- El propietario puede editar sus publicaciones; la moderación puede retirarlas y debe registrar el motivo.
- Una persona no puede iniciar una conversación consigo misma.
- Los mensajes y los favoritos son privados. Los perfiles públicos no muestran el correo de acceso ni una dirección exacta.
- El bloqueo impide iniciar conversaciones o enviar nuevos mensajes entre las cuentas afectadas.
- Una publicación vendida o retirada no admite nuevas conversaciones desde su detalle.
- Marcar un producto como vendido es una declaración del vendedor; el MVP de contacto no verifica el pago ni la entrega.

Antes de la beta se concretarán las categorías permitidas, los motivos de reporte, los límites de fotografías y mensajes y la política de conservación y eliminación de datos.

## Modelo conceptual de información

| Entidad | Responsabilidad |
| --- | --- |
| Perfil | Identidad pública de una cuenta y ciudad del usuario. |
| Categoría | Clasificación del producto. |
| Publicación | Producto, vendedor, precio, moneda, ciudad y estado del anuncio. |
| Imagen de publicación | Fotografías y su orden dentro de una publicación. |
| Favorito | Relación privada entre una cuenta y una publicación. |
| Conversación | Relación entre comprador, vendedor y publicación. |
| Mensaje | Contenido, autor y fecha dentro de una conversación. |
| Bloqueo | Restricción de contacto entre cuentas. |
| Reporte | Motivo, elemento reportado y estado de revisión. |
| Acción de moderación | Medida adoptada, responsable y motivo. |

El esquema de base de datos se diseñará en la fase técnica a partir del modelo confirmado de contacto entre comprador y vendedor.

## Propuesta técnica para la siguiente fase

Flutter y Dart son la base confirmada. Se propone organizar la aplicación por funcionalidades y separar las pantallas de la lógica y el acceso a datos.

| Herramienta propuesta | Uso en Tradeflux |
| --- | --- |
| Riverpod | Gestionar sesión, filtros, carga de datos y estados de interfaz. |
| go_router | Organizar la navegación y el acceso a pantallas que requieren sesión. |
| Supabase | Datos relacionales, cuentas, imágenes y actualizaciones del chat. |
| Git y GitHub Actions | Control de versiones y comprobaciones automáticas durante el desarrollo. |
| Sentry | Seguimiento de errores durante la beta y después del lanzamiento. |
| Firebase Cloud Messaging | Notificaciones push cuando se incorpore la entrega de avisos con la aplicación cerrada. |

Los comentarios en español explicarán especialmente las reglas de negocio, los permisos, los estados de las publicaciones y el funcionamiento del chat. Las pautas completas están en `AGENTS.md`.

Referencias técnicas para la fase 1: [arquitectura Flutter](https://docs.flutter.dev/app-architecture/recommendations), [Riverpod](https://riverpod.dev/docs/introduction/getting_started), [Supabase con Flutter](https://supabase.com/docs/guides/getting-started/tutorials/with-flutter) y [Supabase Realtime](https://supabase.com/docs/guides/realtime).

## Validación de la beta

Se realizará una primera prueba con entre 5 y 10 personas concentradas en una ciudad piloto. Se elegirá una ciudad donde sea posible reunir compradores y vendedores y escuchar sus dificultades. Ese tamaño es una meta de trabajo y no una estimación de demanda.

Observar si cada participante puede publicar un producto, encontrar uno relevante e iniciar una conversación sin ayuda directa. Registrar los puntos de abandono y los problemas que impiden completar el recorrido.

Medir publicaciones activadas, búsquedas sin resultados, aperturas de detalle y conversaciones iniciadas desde una publicación. La instrumentación y el tratamiento de esos datos se definirán antes de recogerlos. Las ventas declaradas se registrarán por separado de las conversaciones.

## Criterios para cerrar la fase 0

- [x] Confirmar el tipo de producto que se venderá.
- [x] Definir país y moneda iniciales.
- [x] Elegir entre contacto directo o compra dentro de Tradeflux.
- [x] Confirmar cobertura para Bolivia con una beta concentrada en una ciudad piloto.
- [x] Confirmar la plataforma de lanzamiento.
- [x] Concretar las categorías iniciales y el modelo de ingresos de la beta.
- [ ] Ajustar y confirmar el alcance, los recorridos y las reglas de negocio del MVP.
- [x] Acordar cómo se evaluará la primera beta.

Con estas decisiones resueltas, la fase 1 podrá preparar el diseño de pantallas, la estructura Flutter, la configuración de desarrollo y el modelo inicial de datos.
