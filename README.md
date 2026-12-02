# Tradeflux

Tradeflux es un marketplace de productos físicos nuevos y usados para Bolivia que se desarrollará con Flutter y Dart en VS Code. Los precios se expresarán en bolivianos y el comprador contactará al vendedor para acordar el pago y la entrega.

La primera versión se lanzará en Android, con cobertura para Bolivia y filtros por ciudad. La beta será gratuita y concentrará entre 5 y 10 participantes en una ciudad piloto que se elegirá según el acceso a compradores y vendedores.

Las categorías iniciales son tecnología, hogar, ropa y accesorios, deportes, libros y estudio, y juegos y pasatiempos.

## Documentación

- [Fase 0 de definición del producto](docs/fase-0.md): propuesta de alcance, usuarios, recorridos, criterios de aceptación y decisiones pendientes.
- [Fase 1 de navegación y prototipo](docs/fase-1.md): pantallas implementadas, recorridos de prueba y límites de la vista previa.
- [Fase 2 de cuentas y permisos](docs/fase-2.md): completada; registro, ingreso, recuperación y perfiles privados verificados.
- [Instrucciones del proyecto](AGENTS.md): prioridad de comentarios explicativos en español y pautas para las siguientes fases.

## Tecnología

La aplicación utiliza Flutter, Dart y los componentes Material de la plantilla actual, Riverpod para el estado compartido y go_router para la navegación. Las pantallas están en español y el código contiene comentarios sobre sus responsabilidades y reglas.

El catálogo inicial contiene seis publicaciones ficticias. Permite buscar por nombre o ciudad, filtrar por categoría, marcar favoritos, abrir el detalle e iniciar un chat de ejemplo. El formulario Publicar permite guardar una vista previa con una ilustración local; el perfil permite editar una identidad ficticia y consultar esas publicaciones.

Los cambios del prototipo se conservan durante la sesión y se reinician al cerrar o reiniciar la aplicación, o al cambiar de cuenta. Las ilustraciones y las conversaciones están identificadas como ejemplos. Desde Perfil → Cuenta de Tradeflux se accede a las cuentas conectadas a Supabase y al perfil privado persistente de la fase 2. El usuario configuró la redirección de correo y confirmó en el emulador los recorridos completos de registro, perfil, sesión y recuperación. Las fotos reales, las publicaciones persistentes y la comunicación entre usuarios corresponden a las siguientes etapas.

## Estructura del código

- `lib/main.dart`: punto de entrada.
- `lib/app.dart`: tema visual e idioma.
- `lib/navigation/`: rutas y barra de las cinco secciones, con navegación independiente por pestaña.
- `lib/core/demo/`: estado inmutable y acciones de la sesión de ejemplo.
- `lib/core/money.dart`: conversión y formato de precios en centavos.
- `lib/features/account/`: autenticación, validaciones y perfiles privados con Supabase; comentarios explicativos en español.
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

Se utilizará el emulador `Medium Phone` creado en Android Studio. Su perfil quedó configurado con gráficos SwiftShader, dos núcleos y arranque en frío. Esta configuración permitió mostrar la interfaz correctamente en este equipo. Iniciarlo desde Device Manager y esperar a que aparezca el escritorio de Android. En VS Code, abrir esta carpeta, seleccionar el emulador como dispositivo y ejecutar la configuración `Tradeflux (Android)` con F5.

Después de configurar Flutter y las herramientas de Android, estos comandos permitirán revisar el entorno y ejecutar la aplicación desde la raíz del proyecto:

```powershell
flutter doctor
flutter devices
flutter run -d <id-del-dispositivo>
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

El primer comando revisa errores y recomendaciones del analizador. Las 24 pruebas cubren el prototipo, cuentas, rutas protegidas, aislamiento entre titulares, configuración y solicitudes del adaptador Supabase. Las pruebas de cuentas interceptan la red y no envían correos. Para reducir la carga de memoria se pueden ejecutar con `flutter test --concurrency=1`.

### Estado de verificación

El análisis de Dart y las diez pruebas de la fase 1 pasaron. La compilación del APK de depuración también pasó con el límite de memoria actual de Gradle. Para el emulador de este equipo se verificó `flutter build apk --debug --target-platform android-x64 --no-pub`.

Se instaló y abrió Tradeflux en el emulador Android. Se comprobaron catálogo, detalle, las cinco pestañas, el formulario con teclado abierto, la conservación del borrador al cambiar de pestaña, el perfil, Mensajes y el estado vacío de Favoritos. Las miniaturas se adaptan al tamaño de su contenedor.

La configuración de `android/gradle.properties` limita el heap de Gradle a 1536 MB, usa dos trabajadores y compila Kotlin dentro del mismo proceso para reducir el consumo simultáneo con el emulador. La compilación con ese ajuste fue verificada.

El motor normal de Flutter (Impeller) quedó habilitado. El ajuste gráfico se aplica al emulador: no hace falta desactivar Impeller en la aplicación ni utilizar el renderizado Skia por software de Flutter.

En este equipo el perfil está en `%USERPROFILE%\.android\avd\Medium_Phone.avd\config.ini`. Se conservó una copia original llamada `config.ini.tradeflux-backup`. Las propiedades verificadas son `hw.gpu.mode=swiftshader`, `hw.cpu.ncore=2`, `fastboot.forceColdBoot=yes` y `fastboot.forceFastBoot=no`.

La preparación requirió liberar espacio en C:. Mantener espacio disponible para las herramientas y los discos del emulador; en la comprobación posterior al arranque quedaban unos 10 GB libres.

Para volver a ejecutar: abrir el emulador desde Android Studio, comprobar `flutter devices` y ejecutar `flutter run -d <id-del-dispositivo>`, o seleccionar el emulador en VS Code y presionar F5.

Referencias: [configuración de Flutter](https://docs.flutter.dev/install), [ejecución desde VS Code](https://docs.flutter.dev/tools/vs-code) y [recarga de cambios](https://docs.flutter.dev/tools/hot-reload).
