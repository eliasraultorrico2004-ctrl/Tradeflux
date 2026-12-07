import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradeflux/app.dart';
import 'package:tradeflux/features/account/domain/account_repository.dart';
import 'package:tradeflux/features/listings/domain/listing_repository.dart';
import 'package:tradeflux/navigation/app_router.dart';
import 'package:tradeflux/navigation/pending_destination.dart';

import 'support/fake_account_repository.dart';
import 'support/fake_listing_repository.dart';
import 'support/fake_social_repository.dart';
import 'support/phone.dart';

Future<void> goSocial(WidgetTester tester, String path) async {
  ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
      .read(appRouterProvider)
      .go(path);
  await tester.pumpAndSettle();
}

void main() {
  late FakeAccountRepository account;
  late FakeListingRepository listings;
  late FakeSocialRepository social;
  setUp(() {
    account = FakeAccountRepository(
      session: const AccountSession(
        userId: 'user-a',
        email: 'a@example.invalid',
      ),
    );
    listings = FakeListingRepository(() => account.currentSession?.userId);
    listings.items[socialListingId] = testListing(
      id: socialListingId,
      owner: 'seller',
    );
    social = FakeSocialRepository(
      () => account.currentSession?.userId,
      listings,
    );
  });
  tearDown(() async {
    await account.dispose();
    await social.dispose();
  });
  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(
      TradefluxApp(
        accountRepository: account,
        listingRepository: listings,
        socialRepository: social,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Favoritos se guarda y comparte entre catálogo, detalle y pestaña',
    (tester) async {
      configurePhone(tester);
      await start(tester);
      await tester.tap(
        find.byKey(const ValueKey('live-favorite-$socialListingId')),
      );
      await tester.pumpAndSettle();
      expect(social.favoriteIds['user-a'], contains(socialListingId));
      await openTab(tester, 'Favoritos');
      expect(find.text('Bicicleta de prueba'), findsOneWidget);
      await tester.tap(find.text('Bicicleta de prueba'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quitar de favoritos'));
      await tester.pumpAndSettle();
      await goSocial(tester, '/favorites');
      expect(find.textContaining('Guardá productos'), findsOneWidget);
    },
  );

  testWidgets(
    'Un favorito fallido no aparece guardado y un anuncio oculto se puede quitar',
    (tester) async {
      configurePhone(tester);
      social.failNextFavorite = true;
      await start(tester);
      await tester.tap(
        find.byKey(const ValueKey('live-favorite-$socialListingId')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('No se pudo guardar el favorito de prueba.'),
        findsOneWidget,
      );
      expect(social.favoriteIds['user-a'], isNull);
      social.favoriteIds['user-a'] = {socialListingId};
      listings.items[socialListingId] = testListing(
        id: socialListingId,
        owner: 'seller',
        status: ListingStatus.paused,
      );
      await goSocial(tester, '/favorites');
      await tester.tap(find.byTooltip('Actualizar favoritos'));
      await tester.pumpAndSettle();
      expect(find.text('Publicación no disponible'), findsOneWidget);
      expect(find.text('Bicicleta de prueba'), findsNothing);
      await tester.tap(find.byTooltip('Quitar favorito no disponible'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Guardá productos'), findsOneWidget);
    },
  );

  testWidgets(
    'Ingresar conserva el producto consultado y protege favoritos, bandeja y chat',
    (tester) async {
      configurePhone(tester);
      account.emit(null);
      await start(tester);
      for (final path in [
        '/favorites',
        '/messages',
        '/conversations/$socialChatId',
      ]) {
        await goSocial(tester, path);
        expect(find.text('Ingresá a Tradeflux'), findsOneWidget);
      }
      await goSocial(
        tester,
        '/auth/login?next=${Uri.encodeComponent('/listings/$socialListingId')}',
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-email')),
        'a@example.invalid',
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-password')),
        'clave de prueba',
      );
      await tester.tap(find.byKey(const ValueKey('account-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Detalle del producto'), findsOneWidget);
      expect(find.byKey(const ValueKey('contact-seller')), findsOneWidget);
    },
  );

  testWidgets(
    'Contactar reutiliza el chat y no aparece sobre una publicación propia',
    (tester) async {
      configurePhone(tester);
      await start(tester);
      await goSocial(tester, '/listings/$socialListingId');
      for (var index = 0; index < 2; index++) {
        final button = find.byKey(const ValueKey('contact-seller'));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.text('Conversación'), findsOneWidget);
        await goSocial(tester, '/listings/$socialListingId');
      }
      expect(social.contactCalls, 2);
      expect(social.chats, hasLength(1));
      listings.items[socialListingId] = testListing(
        id: socialListingId,
        owner: 'user-a',
      );
      await goSocial(tester, '/home');
      await goSocial(tester, '/listings/$socialListingId');
      expect(find.byKey(const ValueKey('contact-seller')), findsNothing);
    },
  );

  testWidgets(
    'Una respuesta perdida conserva texto e ID y reintenta sin duplicar',
    (tester) async {
      configurePhone(tester);
      social.chats[socialChatId] = testConversation();
      social.loseNextSendResponse = true;
      await start(tester);
      await goSocial(tester, '/conversations/$socialChatId');
      await tester.tap(find.byKey(const ValueKey('send-live-message')));
      await tester.pumpAndSettle();
      expect(social.sentIds, isEmpty);
      await tester.enterText(
        find.byKey(const ValueKey('live-message-input')),
        'Hola, ¿sigue disponible?',
      );
      await tester.tap(find.byKey(const ValueKey('send-live-message')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No pudimos confirmar el envío.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('live-message-input')))
            .enabled,
        isFalse,
      );
      await tester.tap(find.byTooltip('Reintentar envío'));
      await tester.pumpAndSettle();
      expect(social.sentIds.toSet(), hasLength(1));
      expect(social.rows[socialChatId], hasLength(1));
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('live-message-input')))
            .controller!
            .text,
        isEmpty,
      );
      expect(find.text('Hola, ¿sigue disponible?'), findsOneWidget);
    },
  );

  testWidgets(
    'Cambios en vivo y error de conexión actualizan sin perder el historial',
    (tester) async {
      configurePhone(tester);
      social.chats[socialChatId] = testConversation();
      social.seedMessages(1);
      await start(tester);
      await goSocial(tester, '/conversations/$socialChatId');
      expect(find.text('Mensaje 1'), findsOneWidget);
      social.seedMessages(1, start: 2);
      social.notifyChat();
      await tester.pumpAndSettle();
      expect(find.text('Mensaje 2'), findsOneWidget);
      social.breakChatConnection();
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Actualización automática interrumpida.'),
        findsOneWidget,
      );
      expect(find.text('Mensaje 2'), findsOneWidget);
      await tester.tap(find.text('Reintentar conexión'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Actualización automática conectada'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Una tercera cuenta no hereda mensajes ni el borrador del titular',
    (tester) async {
      configurePhone(tester);
      social.chats[socialChatId] = testConversation();
      social.seedMessages(1);
      social.favoriteIds['user-a'] = {socialListingId};
      await start(tester);
      await goSocial(tester, '/conversations/$socialChatId');
      await tester.enterText(
        find.byKey(const ValueKey('live-message-input')),
        'Borrador privado A',
      );
      account.emit(
        const AccountSession(userId: 'third', email: 'third@example.invalid'),
      );
      await tester.pumpAndSettle();
      await goSocial(tester, '/conversations/$socialChatId');
      expect(
        find.textContaining('No encontramos una conversación'),
        findsOneWidget,
      );
      expect(find.text('Mensaje 1'), findsNothing);
      expect(find.text('Borrador privado A'), findsNothing);
      await goSocial(tester, '/favorites');
      expect(find.textContaining('Guardá productos'), findsOneWidget);
    },
  );

  testWidgets(
    'Historial pagina y recupera el hueco tras una desconexión larga',
    (tester) async {
      configurePhone(tester);
      social.chats[socialChatId] = testConversation();
      social.seedMessages(50);
      await start(tester);
      await goSocial(tester, '/conversations/$socialChatId');
      social.seedMessages(60, start: 51);
      social.notifyChat();
      await tester.pumpAndSettle();
      final more = find.byKey(const ValueKey('load-older-messages'));
      final scrollable = find
          .descendant(
            of: find.byKey(const ValueKey('live-message-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        more,
        700,
        scrollable: scrollable,
        maxScrolls: 35,
      );
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(social.olderCursors.last.id, socialMessageId(61));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Chat con teclado y letra grande conserva un envío fallido sin desbordes',
    (tester) async {
      configurePhone(tester, size: const Size(320, 700), textScale: 1.6);
      social.chats[socialChatId] = testConversation();
      social.loseNextSendResponse = true;
      await start(tester);
      await goSocial(tester, '/conversations/$socialChatId');
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('live-message-input')),
        'Prueba con teclado abierto.',
      );
      await tester.tap(find.byKey(const ValueKey('send-live-message')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Reintentar envío'), findsOneWidget);
    },
  );

  test(
    'El destino después de ingresar solo admite rutas internas conocidas',
    () {
      final pending = PendingDestination();
      for (final path in [
        'https://example.com',
        '//example.com',
        '/auth/login',
        '/messages?next=https://example.com',
      ]) {
        pending.remember(path);
        expect(pending.take(), isNull);
      }
      pending.remember('/listings/$socialListingId');
      expect(pending.take(), '/listings/$socialListingId');
      expect(pending.take(), isNull);
    },
  );
}
