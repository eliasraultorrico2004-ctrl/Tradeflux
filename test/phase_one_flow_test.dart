import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradeflux/app.dart';

import 'support/phone.dart';

void main() {
  testWidgets('Favoritos se comparte entre detalle y pestañas', (tester) async {
    configurePhone(tester);
    await tester.pumpWidget(const TradefluxApp());
    await tester.pumpAndSettle();
    await openTab(tester, 'Favoritos');
    expect(find.text('Guardá lo que te gusta'), findsOneWidget);

    await openTab(tester, 'Inicio');
    final heart = find.byKey(const ValueKey('favorite-demo-headphones'));
    await tester.ensureVisible(heart);
    await tester.pumpAndSettle();
    await tester.tap(heart);
    await tester.pumpAndSettle();
    await openTab(tester, 'Favoritos');
    expect(find.text('Audífonos inalámbricos'), findsOneWidget);
    expect(find.text('Silla de escritorio'), findsNothing);

    await tester.tap(find.text('Audífonos inalámbricos'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quitar de favoritos'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Guardá lo que te gusta'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Un borrador permanece al cambiar de pestaña', (tester) async {
    configurePhone(tester);
    await tester.pumpWidget(const TradefluxApp());
    await tester.pumpAndSettle();
    await openTab(tester, 'Publicar');
    await tester.enterText(
      find.byKey(const ValueKey('listing-title')),
      'Mi bicicleta',
    );
    await openTab(tester, 'Perfil');
    await openTab(tester, 'Publicar');
    expect(find.text('Mi bicicleta'), findsOneWidget);

    final save = find.byKey(const ValueKey('save-listing-preview'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    // Un formulario incompleto no debe crear una publicación ni cambiar de ruta.
    expect(find.text('Prepará tu publicación'), findsOneWidget);
    expect(find.text('Agregá una foto de ejemplo.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Guarda una vista previa con centavos y evita contactar al propio usuario',
    (tester) async {
      configurePhone(tester);
      await tester.pumpWidget(const TradefluxApp());
      await tester.pumpAndSettle();
      await openTab(tester, 'Publicar');
      await tester.tap(find.byKey(const ValueKey('listing-example-photo')));
      await tester.enterText(
        find.byKey(const ValueKey('listing-title')),
        'Bicicleta de prueba',
      );
      final category = find.byKey(const ValueKey('listing-category'));
      await tester.ensureVisible(category);
      await tester.pumpAndSettle();
      await tester.tap(category);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deportes').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('listing-price')),
        '125,50',
      );
      await tester.enterText(
        find.byKey(const ValueKey('listing-city')),
        'Cochabamba',
      );
      await tester.enterText(
        find.byKey(const ValueKey('listing-description')),
        'Bicicleta en buen estado para probar una publicación.',
      );
      final save = find.byKey(const ValueKey('save-listing-preview'));
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Mis publicaciones'), findsOneWidget);
      expect(find.text('Bicicleta de prueba'), findsOneWidget);
      expect(find.text('Bs 125,50'), findsOneWidget);
      await tester.tap(find.text('Bicicleta de prueba'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Esta es tu vista previa.'), findsOneWidget);
      expect(find.text('Abrir chat de ejemplo'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Perfil editable conserva cambios entre pestañas', (
    tester,
  ) async {
    configurePhone(tester);
    await tester.pumpWidget(const TradefluxApp());
    await tester.pumpAndSettle();
    await openTab(tester, 'Perfil');
    await tester.tap(find.text('Editar perfil de ejemplo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('profile-name')),
      'Andrea Demo',
    );
    await tester.enterText(
      find.byKey(const ValueKey('profile-city')),
      'Tarija',
    );
    await tester.tap(find.byKey(const ValueKey('save-profile-preview')));
    await tester.pumpAndSettle();
    await openTab(tester, 'Inicio');
    await openTab(tester, 'Perfil');
    expect(find.text('Andrea Demo'), findsOneWidget);
    expect(find.text('Tarija · Bolivia'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chat local permite escribir con teclado abierto', (
    tester,
  ) async {
    configurePhone(tester);
    await tester.pumpWidget(const TradefluxApp());
    await tester.pumpAndSettle();
    await openTab(tester, 'Mensajes');
    await tester.tap(find.text('Silla de escritorio'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('chat-message')),
      'Hola, quisiera revisar el estado de la silla.',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('send-demo-message')));
    await tester.pumpAndSettle();
    expect(
      find.text('Hola, quisiera revisar el estado de la silla.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pantalla pequeña y letra grande permiten navegar y editar', (
    tester,
  ) async {
    configurePhone(tester, size: const Size(320, 700), textScale: 1.6);
    await tester.pumpWidget(const TradefluxApp());
    await tester.pumpAndSettle();
    await openTab(tester, 'Favoritos');
    await openTab(tester, 'Publicar');
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('save-listing-preview'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await openTab(tester, 'Perfil');
    await tester.scrollUntilVisible(find.text('Editar perfil de ejemplo'), 160);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar perfil de ejemplo'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-name')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
