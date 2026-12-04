# Fase 2 de cuentas y permisos

Este documento describe el cierre de cuentas. La [fase 3](fase-3.md) reemplaza posteriormente las publicaciones de ejemplo por el catálogo y las fotografías persistentes en el modo conectado.

Estado: fase 2 completada para el alcance de cuentas y perfiles privados en Android de desarrollo, el 2 de diciembre de 2026. El análisis y las 24 pruebas automatizadas pasaron, y los permisos de perfiles se verificaron en la base real. El usuario configuró la redirección de correo y confirmó el registro, la confirmación, el guardado del perfil, la conservación de sesión, el cierre y nuevo ingreso, y la recuperación con una contraseña nueva en el emulador.

## Qué cambió

Desde Perfil → Cuenta de Tradeflux se accede al registro y al ingreso con correo y contraseña. También se puede solicitar recuperación, elegir una nueva contraseña, completar nombre y ciudad del perfil privado y cerrar la sesión de este dispositivo. Los formularios validan sus datos, bloquean envíos repetidos y muestran errores en español.

El registro sin sesión no concede acceso: si Supabase exige confirmar el correo, se informa al usuario y se mantiene el ingreso pendiente. La recuperación muestra una respuesta genérica para no revelar si un correo está registrado. Los enlaces usan PKCE, deben abrirse en el mismo dispositivo que inició la solicitud y únicamente el SDK intercambia su código por una sesión válida.

Las rutas `/account` y `/auth/password` requieren sesión. Un evento válido de recuperación lleva al cambio de contraseña antes de continuar. Las renovaciones de token conservan la navegación; cambiar de titular reconstruye los navegadores y descarta borradores, favoritos, perfil ficticio y mensajes locales. El ID de cada perfil real se obtiene de la sesión, nunca de un formulario o de los metadatos editables del usuario.

El catálogo, Publicar, Favoritos, los chats y el perfil de ejemplo continúan siendo un prototipo local de la fase 1. Por eso siguen disponibles sin cuenta, identificados como ejemplos. Crear una cuenta real no publica productos ni envía mensajes a otras personas. La protección de esas funciones reales se incorporará al reemplazar sus repositorios en las siguientes fases.

## Supabase de desarrollo

Se creó el proyecto **Tradeflux**, referencia `dkpnibayeufutmxdbefk`, en la organización elegida por el usuario y la región `sa-east-1` (São Paulo). El proyecto anterior Tradeweb no se modificó.

La configuración local está en `config/supabase.local.json`, excluida de Git. Contiene únicamente la URL y una clave publicable moderna, que puede distribuirse en el cliente. No se utiliza ninguna clave secreta ni `service_role`. `config/supabase.example.json` documenta el formato para otro entorno. Si faltan valores válidos o la inicialización falla, el prototipo abre, pero las cuentas quedan explícitamente inhabilitadas.

En VS Code se agregó la configuración **Tradeflux (Android con cuentas)**. También se puede ejecutar:

```powershell
flutter run -d emulator-5554 --dart-define-from-file=config/supabase.local.json
```

Cambiar estos valores requiere volver a ejecutar la aplicación; hot reload no cambia los parámetros de compilación. La configuración anterior Tradeflux (Android) conserva el prototipo sin conexión de cuentas.

## Configuración de enlaces de correo verificada

El usuario agregó y mostró esta URL exacta en **Redirect URLs** de [Authentication → URL Configuration del proyecto Tradeflux](https://supabase.com/dashboard/project/dkpnibayeufutmxdbefk/auth/url-configuration):

```text
bo.tradeflux.app://auth/callback
```

La configuración se completó manualmente en el panel de Supabase. La consulta pública de configuración confirmó registro habilitado y confirmación de correo obligatoria. El manifiesto Android acepta ese esquema, host y ruta; desactiva el manejador de enlaces de Flutter para que Supabase/app_links procese el enlace una sola vez. El esquema y el identificador de aplicación son provisionales para desarrollo; antes de distribuir la beta se revisará un enlace HTTPS verificado y el identificador definitivo.

El usuario confirmó en la conversación que recibió el correo de confirmación y que el enlace regresó a la app. Después confirmó el recorrido de perfil, reinicio, cierre y nuevo ingreso, y finalmente informó que funcionó la recuperación de contraseña y el ingreso con la nueva contraseña. Estas comprobaciones manuales reportadas por el usuario completan la verificación de extremo a extremo; las pruebas automatizadas no envían correos ni utilizan sus credenciales.

## Base de datos y permisos

La migración [account_profiles](../supabase/migrations/20261202202323_account_profiles.sql) crea `public.profiles` con ID de Auth, nombre visible, ciudad y fecha de creación del servidor. La CLI generó el archivo y se alineó su versión con el historial devuelto por Supabase después de aplicarlo mediante el conector. No volver a aplicarlo a este proyecto como si estuviera pendiente.

El perfil es privado en esta fase: el visitante no tiene permisos y una cuenta solo puede leer, crear o editar su propia fila. RLS protege las filas y los permisos por columna solo permiten editar nombre y ciudad. El cliente no puede reasignar el propietario, alterar la fecha ni borrar perfiles. El correo permanece en Auth. No se crean triggers con privilegios elevados ni se confía en `user_metadata` para autorizar operaciones.

La política UPDATE incluye SELECT, USING y WITH CHECK. La clave primaria también sirve de índice para buscar al titular. Las restricciones del servidor exigen entre 2 y 60 caracteres después de recortar nombre y ciudad. La ciudad es texto libre por ahora; no valida un catálogo geográfico de municipios.

## Dónde está el código

- `lib/core/config/backend_config.dart`: configuración pública y validación de claves.
- `lib/features/account/domain/account_repository.dart`: contrato de sesiones, perfiles y validaciones.
- `lib/features/account/data/supabase_account_repository.dart`: solicitudes reales y traducción de errores.
- `lib/features/account/application/account_providers.dart`: sesión compartida y perfiles separados por titular.
- `lib/features/account/presentation/`: formularios y cuenta privada.
- `lib/navigation/app_router.dart`: restricciones de acceso y reinicio por cambio de titular.
- `supabase/tests/account_profiles.sql`: comprobación transaccional de permisos.

Los comentarios explican las validaciones, el aislamiento de cuentas, el flujo de recuperación y las políticas SQL en español.

## Verificación realizada

`flutter analyze` pasó sin incidencias y `flutter test --concurrency=1` aprobó 24 pruebas: diez del prototipo, seis recorridos de cuentas, dos pruebas de validación/configuración y seis del adaptador Supabase con HTTP interceptado. Se verifican errores de ingreso, confirmación pendiente, envíos repetidos, recuperación, rutas protegidas, guardado del perfil, aislamiento de borradores entre cuentas, pantalla pequeña con letra ampliada y errores del stream de sesión. La prueba del retorno PKCE usa el SDK instalado y comprueba que una renovación de token no cancele la recuperación.

La prueba SQL se ejecutó en Supabase con los roles `authenticated` y `anon`: lectura y edición propias, bloqueo de otra cuenta, inserción ajena, reasignación, fechas, borrado y nombre vacío. La transacción se revirtió y una consulta posterior confirmó cero usuarios y perfiles de prueba. La revisión de incidencias de seguridad, rendimiento y salud no devolvió hallazgos en el momento de la comprobación.

También se compiló e instaló el APK Android con `--dart-define-from-file=config/supabase.local.json`. La primera compilación instaló Android SDK Platform 35 y CMake 3.22.1 requeridos por las nuevas dependencias. En el emulador se verificaron el catálogo, el acceso desde Perfil y el formulario de ingreso. Un único intento real con un correo ficticio de dominio `.invalid` fue rechazado por Supabase y la app mostró «Correo o contraseña incorrectos». No se creó una cuenta ni se envió correo en esa comprobación. Las capturas y los registros de desarrollo están en `build/verification/`, excluido de Git.

## Referencias

[SDK Flutter de Supabase](https://pub.dev/packages/supabase_flutter), [recuperación de contraseña](https://supabase.com/docs/reference/dart/auth-resetpasswordforemail), [eventos de autenticación](https://supabase.com/docs/reference/dart/auth-onauthstatechange), [redirecciones](https://supabase.com/docs/guides/auth/redirect-urls) y [RLS](https://supabase.com/docs/guides/database/postgres/row-level-security).
