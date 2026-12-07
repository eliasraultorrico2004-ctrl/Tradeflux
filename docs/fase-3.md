# Fase 3 de publicaciones reales y fotografías

Este documento registra el alcance de publicaciones. La [fase 4](fase-4.md) incorpora posteriormente favoritos persistentes y conversaciones privadas al modo conectado.

Estado: implementación conectada a Supabase y verificada técnicamente el 4 de diciembre de 2026. El análisis pasó, las 40 pruebas automatizadas pasaron y se comprobó en Android la selección de una imagen, su subida real, el guardado, el detalle, la pausa y la edición sin reactivar. Falta la revisión del titular con un producto propio. No representa todavía una beta con favoritos y chat reales.

## Alcance implementado

En el modo conectado, Inicio consulta exclusivamente publicaciones reales activas. El catálogo permite combinar título, categoría, ciudad y precio mínimo/máximo. Carga páginas de 20 anuncios, ordenadas por fecha e ID; una fila adicional indica si hay otra página. Una respuesta de una búsqueda anterior se descarta cuando cambian los filtros. Una caída de red muestra un error con reintento, nunca los seis productos ficticios del prototipo.

Publicar requiere sesión. El formulario solicita título, descripción, categoría, condición Nuevo/Usado, precio positivo en bolivianos, ciudad y fotografías. Los precios se almacenan como centavos enteros y conservan hasta dos decimales. Las restricciones de texto se validan tanto en la app como en PostgreSQL. El precio admite hasta nueve dígitos enteros como límite técnico inicial.

El selector utiliza la galería del sistema. Admite JPEG, PNG y WebP, reduce las dimensiones a 1600 por 1600 y comprueba el tamaño, la firma y que pueda decodificarse un fotograma. La primera fotografía es la portada. Se pueden quitar fotos antes de guardar; quitar una existente solo modifica la publicación al confirmar el guardado.

Los límites de **hasta tres fotografías y 5 MB por foto** son una elección técnica inicial, pendiente de validar como regla definitiva antes de la beta. No se añadieron captura de cámara, recorte ni reordenamiento por arrastre. La ciudad sigue siendo texto libre; no valida un catálogo geográfico de municipios.

Desde Perfil → Mis publicaciones, el titular consulta sus últimos 100 anuncios, incluidos borradores, pausados y vendidos. Puede completar un borrador, editar un anuncio, pausarlo, reactivarlo o marcarlo como vendido. El cambio a vendido solicita confirmación y no permite reactivar. Declarar una venta no verifica pago ni entrega.

## Subidas y reintentos

Cada formulario y fotografía reciben un UUID estable. Primero se crea un borrador privado, después se suben las fotos y al finalizar se activa el anuncio. PostgreSQL comprueba que cada ruta pertenece a ese titular y anuncio y que existe en Storage: enviar una ruta inventada no permite publicar.

Si una subida falla, el formulario conserva sus campos y su ID. Un reintento reutiliza los archivos que ya existen, sin sobrescribirlos ni crear otro anuncio. Las fotos subidas a un borrador se registran progresivamente para recuperarlas desde Mis publicaciones después de reiniciar. Los campos locales todavía no enviados se pierden si Android destruye el proceso.

Al editar un anuncio activo, las fotos nuevas permanecen privadas hasta confirmar todos los cambios. Un fallo anterior al guardado final conserva el anuncio público previo. Editar uno pausado conserva la pausa. Después de guardar se intenta limpiar únicamente las fotos anteriores retiradas de la publicación. Un fallo de limpieza no invalida un guardado exitoso; los huérfanos privados requerirán mantenimiento posterior.

Android puede reiniciar la app mientras está abierta la galería. Al arrancar se consume la selección perdida y se informa que debe elegirse de nuevo; no se adjuntan automáticamente archivos de una sesión anterior a otra cuenta. Cambiar de titular reconstruye la navegación y descarta el borrador local. Las operaciones pendientes vuelven a comprobar la identidad antes de continuar.

## Datos y permisos

Las migraciones [marketplace_listings](../supabase/migrations/20261204140108_marketplace_listings.sql) y [consolidate_listing_read_policies](../supabase/migrations/20261204140436_consolidate_listing_read_policies.sql) ya se aplicaron al proyecto `dkpnibayeufutmxdbefk`. Los nombres locales se alinearon con las versiones del historial remoto. No volver a ejecutarlas sobre ese proyecto como si estuvieran pendientes.

`public.listings` almacena propietario, textos, categoría, condición, precio, ciudad, estado, rutas de fotos y fechas del servidor. RLS permite leer activos a visitantes y activos o propios a cuentas autenticadas. Solo el titular puede insertar o editar. Los permisos por columna impiden elegir otro propietario, cambiar el ID o alterar fechas del servidor. Los índices cubren propietario, fecha de catálogo y categoría.

El bucket `listing-photos` es privado. La ruta tiene la forma `usuario/anuncio/foto.ext`. Storage permite subir en un anuncio propio, leer sus fotos al titular y leer al público únicamente fotos referenciadas por anuncios activos. No permite sobrescribir archivos ni borrar fotografías todavía referenciadas. La app descarga mediante el SDK y no crea enlaces públicos permanentes. Una fotografía ya descargada mientras un anuncio estaba activo no se puede retirar del dispositivo de quien la recibió.

El trigger de validación usa `SECURITY INVOKER` y una ruta de búsqueda vacía; no se añadieron funciones que eludan RLS. Se conservó la clave publicable en el cliente y no se usaron metadatos editables como permisos. Los correos y los perfiles de la fase 2 permanecen privados; no se implementó todavía la ficha pública del vendedor.

## Modo conectado y demostración

En VS Code, ejecutar **Tradeflux (Android · Supabase)**. Usa la configuración local existente:

```powershell
flutter run -d emulator-5554 --dart-define-from-file=config/supabase.local.json
```

**Tradeflux (Android · demostración)** conserva los recorridos locales de la fase 1 para revisar el diseño. Sin parámetros de backend no se guardan publicaciones reales. En el modo conectado, Favoritos y Mensajes muestran que sus funciones persistentes corresponden a la próxima fase, sin ofrecer chats ficticios sobre anuncios reales.

## Dónde está la implementación

- `lib/features/listings/domain/listing_repository.dart`: publicaciones, estados, fotografías y contratos.
- `lib/features/listings/data/`: adaptador Supabase y selector nativo de fotos.
- `lib/features/listings/application/listing_providers.dart`: lecturas por sesión, fotos y actualización de pantallas.
- `lib/features/listings/presentation/live_*`: catálogo, formulario, detalle y publicaciones propias.
- `lib/navigation/app_router.dart`: selección del modo y rutas que requieren sesión.
- `supabase/tests/marketplace_listings.sql`: comprobaciones transaccionales de permisos y validaciones.

Los comentarios explican en español los permisos, los estados, la activación posterior a la subida, los reintentos y la separación entre datos reales y ejemplos.

## Verificación

`flutter analyze` pasó sin incidencias. Las 40 pruebas de `flutter test --concurrency=1` incluyen las 24 anteriores y 16 nuevas: ocho recorridos de interfaz y ocho pruebas del adaptador y los archivos. Cubren filtros combinados, paginación, respuestas antiguas, validaciones, cancelación de fotos, reintentos, pérdida de sesión durante una subida, edición pausada, aislamiento entre cuentas y pantalla de 320 por 700 con letra ampliada y teclado.

La prueba SQL se ejecutó en la base real con roles de visitante y dos titulares. Comprobó creación de borrador, bloqueo de activación sin fotos o con rutas inventadas, propiedad de las imágenes, prohibición de editar otro anuncio, precio positivo, visibilidad de activos, ocultación de borradores y pausados y bloqueo de reactivación de vendidos. Solo usa metadatos de Storage: no equivale a una subida de archivo por HTTP. El borrado directo de metadatos también está protegido por Supabase. La transacción se revirtió y se comprobó que no dejó anuncios ni objetos de prueba.

Se compiló e instaló el APK de depuración conectado a Supabase. El emulador conservó la sesión existente y permitió seleccionar una imagen sintética de un píxel desde el Photo Picker de Android. La app la convirtió a JPEG y la subió al bucket privado; el anuncio apareció activo con precio de Bs 1,50 y su detalle descargó y mostró la foto. Luego se pausó y se editó el precio a Bs 2,50: el servidor confirmó 250 centavos, una foto y estado `paused`. La API sin sesión devolvió el catálogo sin ese anuncio y negó su fotografía con «Object not found».

Se dejó deliberadamente el anuncio técnico `09bcb563-8b37-4bb6-9859-97b58bc36b02`, rotulado «PPrueba tecnica Tradeflux - NO esta a la venta», pausado en Mis publicaciones, con su imagen sintética. No se usaron fotos personales ni se borraron datos del titular. Las capturas y los registros quedaron en `build/verification/`, excluido de Git. Se reinició la app al terminar para descartar el borrador local de la comprobación.

La revisión de Supabase permitió corregir una política de lectura redundante. Queda el aviso **Leaked Password Protection Disabled**: el control de contraseñas filtradas requiere Pro o superior según la [documentación oficial](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection). No se cambió el plan ni se habilitó una función de pago. Se revisará esta protección antes de la beta. Los avisos informativos de índices recién creados sin uso no justifican retirarlos antes de tener tráfico representativo.

## Próxima comprobación del titular

Publicar una fotografía propia con los datos de un producto, comprobar el detalle y la persistencia después de reiniciar, editar el precio y pausar el anuncio. Al cerrar sesión, el catálogo público debe excluirlo. Luego se puede reactivar desde Mis publicaciones. No se deben usar Mensajes como contacto real hasta incorporar el chat.

## Referencias

[Selector oficial de imágenes](https://pub.dev/packages/image_picker), [control de acceso de Storage](https://supabase.com/docs/guides/storage/security/access-control), [RLS de PostgreSQL](https://supabase.com/docs/guides/database/postgres/row-level-security) y [cambios de Supabase Flutter v3](https://supabase.com/changelog/supabase-flutter-v3). Se conserva la versión fija 2.18.3 del SDK; una migración mayor se hará por separado con sus comprobaciones de compatibilidad.
