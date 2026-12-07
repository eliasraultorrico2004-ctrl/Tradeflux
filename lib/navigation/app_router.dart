import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/widgets/empty_state.dart';
import '../features/account/application/account_providers.dart';
import '../features/account/presentation/account_screen.dart';
import '../features/account/presentation/auth_screen.dart';
import '../features/catalog/presentation/catalog_screen.dart';
import '../features/catalog/presentation/product_detail_screen.dart';
import '../features/favorites/presentation/favorites_screen.dart';
import '../features/listings/presentation/my_listings_screen.dart';
import '../features/listings/presentation/publish_screen.dart';
import '../features/messages/presentation/chat_screen.dart';
import '../features/messages/presentation/messages_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import 'app_shell.dart';
import '../features/listings/application/listing_providers.dart';
import '../features/listings/presentation/live_catalog_screen.dart';
import '../features/listings/presentation/live_publish_screen.dart';
import '../features/listings/presentation/live_listing_screens.dart';
import '../features/social/application/social_providers.dart';
import '../features/social/presentation/live_favorites_screen.dart';
import '../features/social/presentation/live_inbox_screen.dart';
import '../features/social/presentation/live_chat_screen.dart';
import 'pending_destination.dart';

/// El router no observa el catálogo: debe conservarse cuando cambia un favorito,
/// se guarda un producto o se envía un mensaje. Las pantallas observan sus datos.
final appRouterProvider = Provider<GoRouter>((ref) {
  final live = ref.watch(listingRepositoryProvider) != null;
  final social = ref.watch(socialRepositoryProvider) != null;
  final pending = ref.watch(pendingDestinationProvider);
  // Solo un cambio de titular reconstruye los navegadores y sus formularios.
  // Renovar el token o cambiar de favorito conserva la navegación existente.
  final userId = ref.watch(
    accountSessionProvider.select((session) => session?.userId),
  );
  final refresh = ValueNotifier<int>(0);
  ref.listen(accountSessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);
  final router = GoRouter(
    initialLocation: userId != null
        ? (pending.take() ?? (live ? '/home' : '/account'))
        : '/home',
    refreshListenable: refresh,
    redirect: (_, state) {
      final session = ref.read(accountSessionProvider);
      // El router anterior no debe competir con el nuevo al cambiar de titular.
      if (session?.userId != userId) return null;
      final path = state.uri.path;
      // El cliente mejora la navegación, pero los permisos reales se imponen
      // también con RLS. Escribir /account a mano nunca elude esta comprobación.
      if (session?.recoveringPassword ?? false) {
        return path == '/auth/password' ? null : '/auth/password';
      }
      if (session == null && (path == '/account' || path == '/auth/password')) {
        return '/auth/login';
      }
      // El prototipo conserva sus recorridos locales. En el modo conectado,
      // publicar, consultar borradores o editar requiere una cuenta válida.
      if (live &&
          session == null &&
          (path == '/publish' ||
              path == '/profile/listings' ||
              (social &&
                  (path == '/favorites' ||
                      path == '/messages' ||
                      path.startsWith('/conversations/'))) ||
              (path.startsWith('/listings/') && path.endsWith('/edit')))) {
        pending.remember(path);
        return '/auth/login';
      }
      if (session == null && path.startsWith('/auth/')) {
        pending.remember(state.uri.queryParameters['next']);
      } else if (session == null) {
        pending.clear();
      }
      if (session != null &&
          path.startsWith('/auth/') &&
          path != '/auth/password') {
        return '/account';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (_, _) => '/home'),
      GoRoute(
        path: '/auth/login',
        builder: (_, _) =>
            const AuthScreen(key: ValueKey('login'), mode: AuthFormMode.signIn),
      ),
      GoRoute(
        path: '/auth/register',
        builder: (_, _) => const AuthScreen(
          key: ValueKey('register'),
          mode: AuthFormMode.signUp,
        ),
      ),
      GoRoute(
        path: '/auth/forgot',
        builder: (_, _) => const AuthScreen(
          key: ValueKey('forgot'),
          mode: AuthFormMode.forgotPassword,
        ),
      ),
      GoRoute(
        path: '/auth/password',
        builder: (_, _) => const AuthScreen(
          key: ValueKey('password'),
          mode: AuthFormMode.updatePassword,
        ),
      ),
      GoRoute(
        path: '/account',
        builder: (_, _) =>
            AccountScreen(key: ValueKey(userId), userId: userId ?? ''),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) =>
                    live ? const LiveCatalogScreen() : const CatalogScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/favorites',
                builder: (_, _) => social && userId != null
                    ? LiveFavoritesScreen(key: ValueKey(userId), userId: userId)
                    : live
                    ? const UpcomingMarketplaceScreen(
                        title: 'Favoritos',
                        description: 'Los favoritos de tu cuenta se incorporarán en la próxima fase.',
                      )
                    : const FavoritesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/publish',
                builder: (_, _) =>
                    live ? const LivePublishScreen() : const PublishScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/messages',
                builder: (_, _) => social && userId != null
                    ? LiveInboxScreen(key: ValueKey(userId), userId: userId)
                    : live
                    ? const UpcomingMarketplaceScreen(
                        title: 'Mensajes',
                        description: 'Las conversaciones entre usuarios se incorporarán en la próxima fase.',
                      )
                    : const MessagesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => !live
                    ? const ProfileScreen()
                    : userId == null
                    ? Scaffold(
                        appBar: AppBar(title: const Text('Mi perfil')),
                        body: const Padding(
                          padding: EdgeInsets.all(20),
                          child: AccountEntryCard(),
                        ),
                      )
                    : AccountScreen(key: ValueKey(userId), userId: userId),
                routes: [
                  GoRoute(
                    path: 'listings',
                    builder: (_, _) => live
                        ? const LiveOwnListingsScreen()
                        : const MyListingsScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      // Detalle y conversación se abren sobre la navegación principal, por lo
      // que Atrás regresa a la pestaña y al desplazamiento que originaron la ruta.
      GoRoute(
        path: '/products/:id',
        builder: (_, state) => live
            ? LiveListingDetailScreen(id: state.pathParameters['id']!)
            : ProductDetailScreen(productId: state.pathParameters['id']!),
      ),
      if (live)
        GoRoute(
          path: '/listings/:id',
          builder: (_, state) => LiveListingDetailScreen(
            key: ValueKey('detail-${state.pathParameters['id']}'),
            id: state.pathParameters['id']!,
          ),
          routes: [
            GoRoute(
              path: 'edit',
              builder: (_, state) => LivePublishScreen(
                key: ValueKey('edit-${state.pathParameters['id']}'),
                listingId: state.pathParameters['id']!,
              ),
            ),
          ],
        ),
      GoRoute(
        path: '/chat/:id',
        builder: (_, state) => live
            ? UpcomingMarketplaceScreen(
                title: 'Mensajes',
                description: social
                    ? 'Abrí tu conversación desde Mensajes.'
                    : 'El contacto entre usuarios todavía no está disponible.',
              )
            : ChatScreen(productId: state.pathParameters['id']!),
      ),
      if (social)
        GoRoute(
          path: '/conversations/:id',
          builder: (_, state) => LiveChatScreen(
            key: ValueKey('$userId-${state.pathParameters['id']}'),
            userId: userId ?? '',
            id: state.pathParameters['id']!,
          ),
        ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Página no disponible')),
      body: SingleChildScrollView(
        child: EmptyState(
          icon: Icons.search_off_rounded,
          title: 'No encontramos esta pantalla',
          description: 'Volvé al inicio para seguir explorando Tradeflux.',
          actionLabel: 'Ir al inicio',
          onAction: () => context.go('/home'),
        ),
      ),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
});
