/// Configuración pública incorporada al compilar. Las claves publicables pueden
/// estar en la app; la protección de los datos depende de las políticas RLS.
class BackendConfig {
  const BackendConfig({required this.url, required this.publishableKey});
  const BackendConfig.fromEnvironment()
    : url = const String.fromEnvironment('SUPABASE_URL'),
      publishableKey = const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final String url;
  final String publishableKey;

  /// Se aceptan únicamente proyectos HTTPS y claves modernas publicables.
  /// Rechazar secretos evita empaquetar accidentalmente privilegios de servidor.
  bool get isValid {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        uri.path.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment &&
        publishableKey.startsWith('sb_publishable_') &&
        publishableKey.length > 20;
  }

  // Esquema provisional para la beta Android. Debe figurar también en la lista
  // permitida de Supabase y en el intent-filter del manifiesto de Android.
  static const authCallback = 'bo.tradeflux.app://auth/callback';
}
