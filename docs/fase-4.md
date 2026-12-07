# Fase 4 de favoritos y conversaciones privadas

Estado: implementación conectada a Supabase, con análisis limpio y 60 pruebas automatizadas aprobadas. El APK se compiló e instaló en Android; se comprobó la persistencia de favoritos tras reiniciar y la conexión automática de Mensajes. Los permisos se verificaron en la base real con comprador, vendedor, tercera cuenta y visitante. Para cerrar la validación funcional queda probar un intercambio entre dos cuentas del titular.

## Favoritos persistentes

El corazón de Inicio y Detalle guarda el anuncio en la cuenta y se comparte con Favoritos. Los cambios esperan confirmación del servidor y los errores permiten reintentar. Guardar y quitar solicitan un estado explícito para no invertirlo accidentalmente después de una respuesta perdida. Se bloquean solicitudes simultáneas del mismo anuncio y se descartan lecturas atrasadas de otras operaciones.

Solo el titular puede consultar o quitar sus favoritos. Se agregan sobre anuncios activos; si después el anuncio queda pausado o vendido y ya no es legible, el favorito conserva una fila «Publicación no disponible» que puede quitarse. No se copian sus fotos ni datos ocultos. El titular del anuncio conserva sus permisos de lectura propios. La lista inicial muestra los últimos 100 favoritos y permite actualizar manualmente; no publica eventos de borrado de favoritos por Realtime.

## Conversaciones y mensajes

Contactar al vendedor crea o recupera una conversación para ese comprador y anuncio. Una restricción única evita duplicarla al reintentar o usar dos dispositivos. El servidor valida al comprador y deriva el vendedor y el título a partir de una publicación activa. No se puede iniciar un chat consigo mismo ni sobre un anuncio pausado o vendido.

El chat existente conserva su historial y permite continuar la conversación si el anuncio se pausa o se marca vendido. Esta decisión inicial permite cerrar acuerdos ya iniciados; no permite abrir nuevas conversaciones sobre esos anuncios. El encabezado conserva una instantánea del título público inicial. Se identifica al interlocutor como Comprador o Vendedor, sin publicar el correo ni consultar su perfil privado.

Cada mensaje guarda texto, autor y fecha del servidor. Admite entre 1 y 1000 caracteres Unicode; el servidor también rechaza mensajes vacíos y excesivos. No hay permisos de edición o borrado desde el cliente. Se cargan los últimos 50 mensajes y se pueden pedir páginas anteriores, con cursor de fecha e ID para no perder empates de tiempo.

La bandeja muestra las últimas 100 conversaciones, su último mensaje y su fecha. La vista SQL usa `security_invoker = true`: aplica los permisos del participante sobre conversaciones y mensajes, sin funciones que eludan RLS ni permisos para alterar fechas.

## Entrega y conexión

La pantalla conserva un UUID y el texto durante un envío incierto. El reintento usa exactamente ese par; la base ignora un ID duplicado y el adaptador comprueba que el registro confirmado pertenezca a ese autor, conversación y texto. Así una respuesta perdida no genera dos mensajes ni informa un éxito de otro contenido.

Mientras falta confirmación, el texto queda protegido y el botón permite reintentar. El borrador y su ID pendiente viven en la pantalla, no en una cola persistente: cerrar la app puede descartarlos. Un mensaje ya confirmado en el servidor sigue en el historial al regresar. No se afirma que el destinatario lo haya leído.

Las señales en vivo escuchan únicamente inserciones de `conversations` y `messages`. Supabase comprueba SELECT/RLS antes de entregarlas; no se usa Broadcast ni se escuchan borrados, que no tienen la misma autorización de filas. Los canales se cancelan y los temporizadores se liberan al salir del ámbito correspondiente o cambiar de cuenta.

Al suscribirse o reconectar, la app consulta de nuevo el historial para recuperar eventos perdidos. Si una desconexión larga separó dos páginas, reinicia desde la reciente para que «Cargar mensajes anteriores» recorra también el hueco. Los errores de conexión conservan el historial y ofrecen actualización manual y reintento. La reconexión automática pertenece al SDK; se desactiva el reintento adicional del proveedor para evitar crear canales duplicados por el mismo corte.

El indicador de la barra distingue conectando, conectado e interrumpido. Describe la conexión de actualización, no la entrega a otro dispositivo ni una confirmación de lectura. No se incorporan notificaciones push, presencia, indicador de escritura ni archivos adjuntos en esta fase.

## Sesión y navegación

Favoritos, Mensajes y `/conversations/:id` requieren sesión. Al ingresar se puede regresar al anuncio o pantalla interna que motivó el acceso. Solo se aceptan destinos conocidos; las direcciones externas y rutas de autenticación se descartan. El router anterior no compite con el nuevo al cambiar el titular.

Los proveedores privados se separan por ID de cuenta y las pantallas por titular y conversación. Las escrituras incluyen el actor capturado al iniciarse y el servidor lo compara con `auth.uid()`. Si cambia el token mientras espera una petición, no se atribuye la acción a la cuenta nueva. El vendedor y el título de la conversación siguen derivados por el servidor; ningún metadato editable sirve para autorizar.

## Implementación y base de datos

- `lib/features/social/domain/social_repository.dart`: contratos y modelos privados.
- `lib/features/social/data/supabase_social_repository.dart`: consultas, escrituras, confirmación de envíos y suscripciones.
- `lib/features/social/application/social_providers.dart`: estado por titular y conexión de actualizaciones.
- `lib/features/social/presentation/`: favoritos, bandeja y conversación.
- `lib/navigation/pending_destination.dart`: destinos internos permitidos durante el acceso.
- [private_favorites_and_messages](../supabase/migrations/20261204235604_private_favorites_and_messages.sql): tablas, políticas, vista y publicación de Realtime.
- [bind_social_writes_to_session](../supabase/migrations/20261205000711_bind_social_writes_to_session.sql): actor capturado y validado por RLS.
- [private_social.sql](../supabase/tests/private_social.sql): pruebas transaccionales de privacidad e idempotencia.

Las migraciones ya se aplicaron al proyecto `dkpnibayeufutmxdbefk`; sus versiones locales corresponden al historial remoto y no deben volver a aplicarse como pendientes. Todas las tablas expuestas tienen RLS, permisos por operación/columna e índices de propiedad y conversación. Se mantiene la clave publicable del cliente y el SDK fijo de la fase anterior.

Los comentarios están en español y explican los permisos, los reintentos, el aislamiento de cuentas, los cursores de historial y la liberación de suscripciones.

## Verificación realizada

El análisis pasó y las 60 pruebas aprobaron: las 40 anteriores y 20 nuevas de interfaz, contrato y adaptador HTTP. Cubren favoritos compartidos y fallidos, anuncios no disponibles, acceso y retorno al producto, conversación única, envío con respuesta perdida, validación del registro confirmado, cambio de cuenta durante una petición, llegada de mensajes, error/reintento de conexión, huecos del historial, teclado y letra ampliada. Todas las pruebas automatizadas del cliente usan actores y mensajes sintéticos sin red real.

La prueba SQL se ejecutó como los roles de comprador, vendedor, tercero y visitante. Comprobó favoritos propios, idempotencia, autor y participantes no falsificables, mensajes inmutables, límites de texto, lectura privada de la vista, bloqueo de nuevas conversaciones sobre un anuncio pausado y continuación de las existentes. La transacción se revirtió: no creó conversaciones persistentes ni emitió mensajes a cuentas reales. Una consulta posterior confirmó cero filas nuevas de favoritos, conversaciones y mensajes.

El 4 de diciembre de 2026 se instaló el APK de esta fase en el emulador Medium Phone. La sesión existente se restauró; se reactivó temporalmente el anuncio técnico de la fase 3, se guardó como favorito y se comprobó su presencia después de forzar el cierre y volver a abrir la app. Al terminar se quitó ese favorito y se dejó el anuncio nuevamente pausado. La consulta final confirmó cero favoritos, conversaciones y mensajes. En Mensajes se comprobó el estado vacío y el indicador «Actualización automática conectada»; esto verifica la suscripción, sin afirmar un intercambio entre dispositivos. No se enviaron mensajes reales.

Las consultas REST como visitante a `favorites`, `conversations`, `messages` y `conversation_inbox` devolvieron 401, sin exponer registros privados.

La revisión de Supabase conservó únicamente el aviso de protección de contraseñas filtradas desactivada, ya documentado en la fase 3. Activarlo requiere Pro o superior según la [documentación oficial](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection); no se cambió el plan.

## Prueba pendiente entre cuentas

Con un producto activo de la cuenta A, ingresar con una cuenta B y abrir su detalle. Guardarlo en Favoritos, tocar Contactar al vendedor y enviar un mensaje. Volver a A para consultar y responder desde Mensajes; comprobar después la respuesta con B y la persistencia al reiniciar. Con ambos dispositivos abiertos se podrá verificar la actualización automática entre ellos; con un solo emulador se puede probar persistencia cambiando de cuenta.

La revisión con dos cuentas es necesaria antes de dar por cerrado este recorrido. No se incluyen todavía bloqueo, reportes, moderación, ficha pública del vendedor ni política definitiva de retención: se concretarán antes de invitar a la beta.

## Referencias

[Postgres Changes y autorización por filas](https://supabase.com/docs/guides/realtime/postgres-changes), [suscripciones en Flutter](https://supabase.com/docs/reference/dart/subscribe) y [RLS](https://supabase.com/docs/guides/database/postgres/row-level-security).
