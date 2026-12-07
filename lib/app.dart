import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'navigation/app_router.dart';
import 'core/demo/demo_marketplace.dart';
import 'features/account/application/account_providers.dart';
import 'features/account/domain/account_repository.dart';
import 'features/listings/domain/listing_repository.dart';
import 'features/listings/application/listing_providers.dart';
import 'features/listings/data/listing_photo_picker.dart';
import 'features/social/domain/social_repository.dart';
import 'features/social/application/social_providers.dart';

/// Configura el idioma y la identidad visual compartida de la aplicación.
class TradefluxApp extends StatelessWidget {
  const TradefluxApp({
    this.accountRepository = const UnavailableAccountRepository(),
    this.listingRepository,
    this.socialRepository,
    this.photoPicker,
    this.lostPhotoSelection = false,
    super.key,
  });
  final AccountRepository accountRepository;
  final ListingRepository? listingRepository;
  final SocialRepository? socialRepository;
  final ListingPhotoPicker? photoPicker;
  final bool lostPhotoSelection;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      accountRepositoryProvider.overrideWithValue(accountRepository),
      listingRepositoryProvider.overrideWithValue(listingRepository),
      socialRepositoryProvider.overrideWithValue(socialRepository),
      if (photoPicker != null)
        listingPhotoPickerProvider.overrideWithValue(photoPicker!),
      lostPhotoSelectionProvider.overrideWithValue(lostPhotoSelection),
    ],
    child: const _TradefluxRoot(),
  );
}

/// Un único ámbito mantiene los ejemplos y la cuenta en proveedores distintos.
class _TradefluxRoot extends ConsumerWidget {
  const _TradefluxRoot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(accountSessionProvider.select((session) => session?.userId), (
      previous,
      next,
    ) {
      // Un cambio de titular descarta favoritos, mensajes y borradores locales.
      // Así otra persona que use el dispositivo no hereda la sesión de ejemplo.
      if (previous != next) ref.invalidate(demoMarketplaceProvider);
    });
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
