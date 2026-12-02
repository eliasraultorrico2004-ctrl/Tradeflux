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

/// El router no observa el catálogo: debe conservarse cuando cambia un favorito,
/// se guarda un producto o se envía un mensaje. Las pantallas observan sus datos.
final appRouterProvider = Provider<GoRouter>((ref) {
  // Solo un cambio de titular reconstruye los navegadores y sus formularios.
  // Renovar el token o cambiar de favorito conserva la navegación existente.
  final userId = ref.watch(
    accountSessionProvider.select((session) => session?.userId),
  );
  final refresh = ValueNotifier<int>(0);
  ref.listen(accountSessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);
  final router = GoRouter(
    initialLocation: userId == null ? '/home' : '/account',
    refreshListenable: refresh,
    redirect: (_, state) {
      final session = ref.read(accountSessionProvider);
      final path = state.uri.path;
      // El cliente mejora la navegación, pero los permisos reales se imponen
      // también con RLS. Escribir /account a mano nunca elude esta comprobación.
      if (session?.recoveringPassword ?? false) {
        return path == '/auth/password' ? null : '/auth/password';
      }
      if (session == null && (path == '/account' || path == '/auth/password')) {
        return '/auth/login';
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
              GoRoute(path: '/home', builder: (_, _) => const CatalogScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/favorites',
                builder: (_, _) => const FavoritesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/publish',
                builder: (_, _) => const PublishScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/messages',
                builder: (_, _) => const MessagesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'listings',
                    builder: (_, _) => const MyListingsScreen(),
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
        builder: (_, state) =>
            ProductDetailScreen(productId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (_, state) =>
            ChatScreen(productId: state.pathParameters['id']!),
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
