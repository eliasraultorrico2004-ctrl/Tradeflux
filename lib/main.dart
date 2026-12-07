import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'app.dart';
import 'core/config/backend_config.dart';
import 'features/account/data/supabase_account_repository.dart';
import 'features/account/domain/account_repository.dart';
import 'features/listings/domain/listing_repository.dart';
import 'features/listings/data/supabase_listing_repository.dart';
import 'features/listings/data/listing_photo_picker.dart';
import 'features/social/domain/social_repository.dart';
import 'features/social/data/supabase_social_repository.dart';

/// Inicia Tradeflux. La configuración visual vive en [TradefluxApp] para poder
/// probar las pantallas sin volver a ejecutar este punto de entrada.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const config = BackendConfig.fromEnvironment();
  AccountRepository repository = const UnavailableAccountRepository();
  ListingRepository? listingRepository;
  SocialRepository? socialRepository;
  bool lostPhotoSelection = false;
  if (config.isValid) {
    try {
      await sb.Supabase.initialize(
        url: config.url,
        publishableKey: config.publishableKey,
        debug: false,
        authOptions: sb.FlutterAuthClientOptions(
          authFlowType: sb.AuthFlowType.pkce,
          // Solo el SDK interpreta los enlaces de autenticación. No aceptamos
          // códigos de otras rutas ni derivamos permisos de parámetros de URL.
          detectSessionInUriPredicate: (uri) =>
              uri.scheme == 'bo.tradeflux.app' &&
              uri.host == 'auth' &&
              uri.path == '/callback',
        ),
      );
      repository = SupabaseAccountRepository(sb.Supabase.instance.client);
      listingRepository = SupabaseListingRepository(
        sb.Supabase.instance.client,
      );
      socialRepository = SupabaseSocialRepository(sb.Supabase.instance.client);
      lostPhotoSelection =
          await SystemListingPhotoPicker.discardLostSelection();
    } catch (_) {
      // Un fallo al restaurar la configuración no bloquea el catálogo de
      // ejemplo. La cuenta queda inhabilitada y nunca se inventa una sesión.
    }
  }
  runApp(
    TradefluxApp(
      accountRepository: repository,
      listingRepository: listingRepository,
      socialRepository: socialRepository,
      lostPhotoSelection: lostPhotoSelection,
    ),
  );
}
