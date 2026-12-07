# Tradeflux

Tradeflux es un marketplace de productos físicos nuevos y usados para Bolivia que se desarrollará con Flutter y Dart en VS Code. Los precios se expresarán en bolivianos y el comprador contactará al vendedor para acordar el pago y la entrega.

La primera versión se lanzará en Android, con cobertura para Bolivia y filtros por ciudad. La beta será gratuita y concentrará entre 5 y 10 participantes en una ciudad piloto que se elegirá según el acceso a compradores y vendedores.

Las categorías iniciales son tecnología, hogar, ropa y accesorios, deportes, libros y estudio, y juegos y pasatiempos.

## Documentación

- [Fase 0 de definición del producto](docs/fase-0.md): propuesta de alcance, usuarios, recorridos, criterios de aceptación y decisiones pendientes.
- [Fase 1 de navegación y prototipo](docs/fase-1.md): pantallas implementadas, recorridos de prueba y límites de la vista previa.
- [Fase 2 de cuentas y permisos](docs/fase-2.md): completada; registro, ingreso, recuperación y perfiles privados verificados.
- [Fase 3 de publicaciones y fotografías](docs/fase-3.md): catálogo real, creación y edición, fotos, pausas y anuncios vendidos.
- [Fase 4 de favoritos y conversaciones](docs/fase-4.md): favoritos persistentes y chat privado, con validación entre dos cuentas pendiente.
- [Instrucciones del proyecto](AGENTS.md): prioridad de comentarios explicativos en español y pautas para las siguientes fases.

## Tecnología

La aplicación utiliza Flutter, Dart y los componentes Material de la plantilla actual, Riverpod para el estado compartido y go_router para la navegación. Las pantallas están en español y el código contiene comentarios sobre sus responsabilidades y reglas.

En el modo conectado a Supabase, el catálogo muestra publicaciones reales activas y permite filtrar por título, categoría, ciudad y precio, con paginación. Una cuenta puede publicar con fotos de galería, editar, pausar, reactivar o declarar vendido un anuncio. Los borradores y las fotos de anuncios pausados o vendidos solo están disponibles para su titular. Los límites iniciales son tres fotos de hasta 5 MB cada una.

La configuración de demostración conserva los seis productos ficticios y los recorridos locales de la fase 1. Esos datos no se mezclan con el catálogo real. En el modo conectado, los corazones guardan favoritos privados y Contactar al vendedor abre una conversación persistente entre comprador y vendedor, con actualizaciones en vivo. Las cuentas y el perfil privado de la fase 2 siguen funcionando; el usuario ya verificó registro, sesión y recuperación.

## Estructura del código

- `lib/main.dart`: punto de entrada.
- `lib/app.dart`: tema visual e idioma.
- `lib/navigation/`: rutas y barra de las cinco secciones, con navegación independiente por pestaña.
- `lib/core/demo/`: estado inmutable y acciones de la sesión de ejemplo.
- `lib/core/money.dart`: conversión y formato de precios en centavos.
- `lib/features/account/`: autenticación, validaciones y perfiles privados con Supabase; comentarios explicativos en español.
- `lib/features/listings/domain/`, `data/` y `application/`: contratos, almacenamiento y estado de publicaciones reales.
- `lib/features/listings/presentation/live_*`: catálogo real, fotos, formulario, detalle y gestión propia.
- `lib/features/social/`: favoritos, conversaciones, mensajes y actualizaciones privadas por sesión.
- `supabase/migrations/` y `supabase/tests/`: esquema aplicado y prueba transaccional de permisos.
- `lib/features/catalog/domain/`: modelo de producto y categorías.
- `lib/features/catalog/data/`: publicaciones de ejemplo.
- `lib/features/catalog/presentation/`: catálogo, detalle e ilustraciones locales.
- `lib/features/favorites/`, `listings/`, `messages/` y `profile/`: favoritos, formulario, conversaciones y perfil.
- `test/catalog_flow_test.dart`: pruebas de filtros combinados y navegación.
- `test/phase_one_flow_test.dart`: recorridos entre pestañas, formularios, perfil y chat.
- `test/money_test.dart`: validación de precios y centavos.

El identificador Android `com.example.tradeflux` es provisional para desarrollo y deberá definirse antes de publicar en una tienda.

## Cómo se probará la aplicación

Se utiliza el emulador `Medium Phone` creado en Android Studio, configurado con SwiftShader, dos núcleos y arranque en frío. Iniciarlo desde Device Manager y esperar al escritorio de Android. En VS Code, seleccionar el emulador y ejecutar **Tradeflux (Android · Supabase)** con F5. La configuración **Tradeflux (Android · demostración)** conserva el prototipo local.

Después de configurar Flutter y las herramientas de Android, estos comandos permitirán revisar el entorno y ejecutar la aplicación desde la raíz del proyecto:

```powershell
flutter doctor
flutter devices
flutter run -d <id-del-dispositivo> --dart-define-from-file=config/supabase.local.json
```

Sustituir `<id-del-dispositivo>` por el identificador mostrado en `flutter devices`. En la comprobación del primer arranque, el emulador encendido se identificó como `emulator-5554`, por lo que el comando fue `flutter run -d emulator-5554`.

Mientras `flutter run` permanece abierto, presionar `r` para aplicar los cambios mediante hot reload. En VS Code también se puede usar el botón de hot reload durante una sesión de depuración.

La revisión posterior confirmó Flutter 3.50.1 y Dart 3.14.0 en `C:\src\flutter`, con `C:\src\flutter\bin` registrado en el PATH del usuario. Las terminales abiertas antes de ese cambio pueden necesitar reiniciarse para reconocer los comandos.

La revisión posterior confirmó las herramientas de Android configuradas, las licencias aceptadas y la conexión a los servicios necesarios. La nueva herramienta Android CLI indica que la opción `--licenses` ya no es necesaria; no hace falta repetir el comando si `flutter doctor` confirma las licencias.

El aviso sobre componentes de Visual Studio corresponde a compilar aplicaciones de escritorio Windows, que queda fuera del objetivo Android inicial.

### NDK necesario para la compilación

Flutter 3.50.1 solicita NDK 28.2.13676358. En este equipo, la instalación automática de Gradle falló porque la compatibilidad con `sdkmanager` pasó un nombre de paquete que la nueva Android CLI no reconoció.

Para instalar esa versión con Android CLI, el identificador que devuelve su catálogo es `ndk/28.2.13676358`:

```powershell
& "$env:LOCALAPPDATA\Android\sdk\cmdline-tools\latest\bin\android.exe" --no-metrics sdk install "ndk/28.2.13676358"
```

También se puede seleccionar esa versión de NDK (Side by side) desde SDK Manager en Android Studio, activando Show Package Details. La primera instalación descarga el compilador y sus herramientas; las compilaciones posteriores reutilizan esos componentes.

## Verificaciones de desarrollo

```powershell
flutter analyze
flutter test
```

El primer comando revisa errores y recomendaciones del analizador. Las 60 pruebas cubren el prototipo, cuentas, publicaciones, fotos, favoritos, chat, rutas protegidas, aislamiento entre titulares, reintentos y solicitudes de los adaptadores Supabase. Las pruebas interceptan la red y no envían correos ni mensajes reales. Para reducir la carga de memoria se pueden ejecutar con `flutter test --concurrency=1`.

### Estado de verificación

El análisis de Dart y las 60 pruebas de las fases implementadas pasaron. El APK de la fase 4 se compiló e instaló con el límite de memoria actual de Gradle. En Android se comprobó que un favorito persiste después de reiniciar la app y que Mensajes conecta su actualización automática. Se retiró el favorito de prueba y el anuncio técnico quedó pausado. Falta verificar un intercambio de mensajes entre dos cuentas del titular. Para el emulador se utilizó `flutter build apk --debug --target-platform android-x64 --no-pub --dart-define-from-file=config/supabase.local.json`.

La fase 3 ya había verificado selección y subida real de una imagen sintética, guardado, detalle, pausa y edición sin reactivar; la API de visitante ocultó el anuncio pausado y rechazó su fotografía.

Se instaló y abrió Tradeflux en el emulador Android. Se comprobaron catálogo, detalle, las cinco pestañas, el formulario con teclado abierto, la conservación del borrador al cambiar de pestaña, el perfil, Mensajes y el estado vacío de Favoritos. Las miniaturas se adaptan al tamaño de su contenedor.

La configuración de `android/gradle.properties` limita el heap de Gradle a 1536 MB, usa dos trabajadores y compila Kotlin dentro del mismo proceso para reducir el consumo simultáneo con el emulador. La compilación con ese ajuste fue verificada.

El motor normal de Flutter (Impeller) quedó habilitado. El ajuste gráfico se aplica al emulador: no hace falta desactivar Impeller en la aplicación ni utilizar el renderizado Skia por software de Flutter.

En este equipo el perfil está en `%USERPROFILE%\.android\avd\Medium_Phone.avd\config.ini`. Se conservó una copia original llamada `config.ini.tradeflux-backup`. Las propiedades verificadas son `hw.gpu.mode=swiftshader`, `hw.cpu.ncore=2`, `fastboot.forceColdBoot=yes` y `fastboot.forceFastBoot=no`.

La preparación requirió liberar espacio en C:. Mantener espacio disponible para las herramientas y los discos del emulador; en la comprobación posterior al arranque quedaban unos 10 GB libres.

Para volver a ejecutar: abrir el emulador desde Android Studio, comprobar `flutter devices` y ejecutar `flutter run -d <id-del-dispositivo> --dart-define-from-file=config/supabase.local.json`, o seleccionar el emulador y la configuración **Tradeflux (Android · Supabase)** en VS Code y presionar F5.

Referencias: [configuración de Flutter](https://docs.flutter.dev/install), [ejecución desde VS Code](https://docs.flutter.dev/tools/vs-code) y [recarga de cambios](https://docs.flutter.dev/tools/hot-reload).
