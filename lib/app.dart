import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'navigation/app_router.dart';

/// Configura el idioma y la identidad visual compartida de la aplicación.
class TradefluxApp extends StatelessWidget {
  const TradefluxApp({super.key});

  @override
  Widget build(BuildContext context) =>
      const ProviderScope(child: _TradefluxRoot());
}

/// Un único ámbito de Riverpod mantiene la sesión de ejemplo entre rutas.
class _TradefluxRoot extends ConsumerWidget {
  const _TradefluxRoot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ColorScheme.fromSeed(seedColor: const Color(0xFF006A60));

    return MaterialApp.router(
      title: 'Tradeflux',
      debugShowCheckedModeBanner: false,
      // Localizar también los controles del sistema evita mezclar español e
      // inglés en acciones como copiar texto o volver a la pantalla anterior.
      locale: const Locale('es', 'BO'),
      supportedLocales: const [Locale('es', 'BO')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: colors,
        scaffoldBackgroundColor: const Color(0xFFF7F8F5),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7F8F5),
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          errorMaxLines: 3,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
