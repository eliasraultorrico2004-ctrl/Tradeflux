import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradeflux/app.dart';
import 'package:tradeflux/features/account/domain/account_repository.dart';
import 'package:tradeflux/features/listings/domain/listing_repository.dart';
import 'package:tradeflux/navigation/app_router.dart';

import 'support/fake_account_repository.dart';
import 'support/fake_listing_repository.dart';
import 'support/phone.dart';

Future<void> _go(WidgetTester tester, String path) async {
  ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
      .read(appRouterProvider)
      .go(path);
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  final button = find.byKey(const ValueKey('save-live-listing'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester) async {
  for (final entry in {
    'live-listing-title': 'Bicicleta de prueba',
    'live-listing-price': '125,50',
    'live-listing-city': 'Tarija',
    'live-listing-description': 'Bicicleta cuidada para probar publicaciones.',
  }.entries) {
    await tester.enterText(find.byKey(ValueKey(entry.key)), entry.value);
  }
}

void main() {
  late FakeAccountRepository account;
  late FakeListingRepository listings;
  late FakeListingPhotoPicker picker;
  setUp(() {
    account = FakeAccountRepository(
      session: const AccountSession(userId: 'user-a', email: 'a@example.com'),
    );
    listings = FakeListingRepository(() => account.currentSession?.userId);
    picker = FakeListingPhotoPicker();
  });
  tearDown(() => account.dispose());
  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(
      TradefluxApp(
        accountRepository: account,
        listingRepository: listings,
        photoPicker: picker,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('El catálogo real vacío no se sustituye por los seis ejemplos', (
    tester,
  ) async {
    configurePhone(tester);
    await start(tester);
    expect(find.textContaining('Todavía no hay publicaciones'), findsOneWidget);
    expect(find.text('Audífonos inalámbricos'), findsNothing);
    await openTab(tester, 'Mensajes');
    expect(
      find.textContaining('conversaciones entre usuarios'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Publicar y editar requieren sesión también mediante enlace directo',
    (tester) async {
      configurePhone(tester);
      account.emit(null);
      await start(tester);
      await _go(tester, '/publish');
      expect(find.text('Ingresá a Tradeflux'), findsOneWidget);
      await _go(tester, '/listings/ajeno/edit');
      expect(find.text('Ingresá a Tradeflux'), findsOneWidget);
      await _go(tester, '/profile/listings');
      expect(find.text('Ingresá a Tradeflux'), findsOneWidget);
      expect(listings.savedIds, isEmpty);
    },
  );

  testWidgets('Cancelar foto y formulario incompleto no publican', (
    tester,
  ) async {
    configurePhone(tester);
    await start(tester);
    await _go(tester, '/publish');
    picker.cancelled = true;
    await tester.tap(find.byKey(const ValueKey('pick-listing-photo')));
    await tester.pumpAndSettle();
    await _save(tester);
    expect(listings.savedIds, isEmpty);
    expect(find.text('Agregá al menos una fotografía.'), findsOneWidget);
  });

  testWidgets('Un error conserva campos y reintenta con el mismo ID', (
    tester,
  ) async {
    configurePhone(tester);
    await start(tester);
    await _go(tester, '/publish');
    await tester.tap(find.byKey(const ValueKey('pick-listing-photo')));
    await tester.pumpAndSettle();
    await _fill(tester);
    listings.nextSaveFailure = const ListingFailure('Sin conexión de prueba.');
    await _save(tester);
    expect(find.text('Sin conexión de prueba.'), findsOneWidget);
    expect(find.text('Bicicleta de prueba'), findsOneWidget);
    await _save(tester);
    expect(listings.savedIds.length, 2);
    expect(listings.savedIds.toSet().length, 1);
    expect(listings.lastInput?.priceCentavos, 12550);
    expect(find.text('Mis publicaciones'), findsOneWidget);
  });

  testWidgets('El propietario pausa y otra cuenta no puede editar', (
    tester,
  ) async {
    configurePhone(tester);
    listings.items['listing-a'] = testListing();
    await start(tester);
    await _go(tester, '/listings/listing-a');
    final pause = find.text('Pausar publicación');
    await tester.ensureVisible(pause);
    await tester.tap(pause);
    await tester.pumpAndSettle();
    expect(listings.items['listing-a']?.status, ListingStatus.paused);
    account.emit(
      const AccountSession(userId: 'user-b', email: 'b@example.com'),
    );
    await tester.pumpAndSettle();
    await _go(tester, '/listings/listing-a/edit');
    expect(find.textContaining('pertenece a otra cuenta'), findsOneWidget);
    expect(find.byKey(const ValueKey('save-live-listing')), findsNothing);
  });

  testWidgets('Cambiar cuenta descarta el borrador y sus fotos', (
    tester,
  ) async {
    configurePhone(tester);
    await start(tester);
    await _go(tester, '/publish');
    await tester.tap(find.byKey(const ValueKey('pick-listing-photo')));
    await tester.pumpAndSettle();
    await _fill(tester);
    account.emit(
      const AccountSession(userId: 'user-b', email: 'b@example.com'),
    );
    await tester.pumpAndSettle();
    await _go(tester, '/publish');
    expect(find.text('Bicicleta de prueba'), findsNothing);
    expect(find.text('Fotografías · 0/3'), findsOneWidget);
  });

  testWidgets('Filtros nuevos descartan respuestas viejas y permiten paginar', (
    tester,
  ) async {
    configurePhone(tester);
    final old = Completer<List<Listing>>();
    listings.searchHandler = (query, offset) async {
      if (query.text.isEmpty) return old.future;
      return List.generate(
        offset == 0 ? 21 : 1,
        (index) => testListing(id: 'row-${index + offset}'),
      );
    };
    await tester.pumpWidget(
      TradefluxApp(
        accountRepository: account,
        listingRepository: listings,
        photoPicker: picker,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.byKey(const ValueKey('live-search')),
      'Bicicleta',
    );
    await tester.tap(find.byKey(const ValueKey('live-apply-filters')));
    await tester.pumpAndSettle();
    old.complete([testListing(id: 'old-result')]);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('old-result')), findsNothing);
    final more = find.byKey(const ValueKey('live-load-more'));
    await tester.scrollUntilVisible(
      more,
      1200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('live-catalog-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('live-load-more')), findsNothing);
    expect(listings.searchCalls, 3);
  });

  testWidgets('Pantalla pequeña y teclado permiten guardar sin desbordes', (
    tester,
  ) async {
    configurePhone(tester, size: const Size(320, 700), textScale: 1.6);
    await start(tester);
    await _go(tester, '/publish');
    await tester.ensureVisible(
      find.byKey(const ValueKey('pick-listing-photo')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-listing-photo')));
    await tester.pumpAndSettle();
    await _fill(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    await _save(tester);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(listings.savedIds, hasLength(1));
    expect(tester.takeException(), isNull);
  });
}
