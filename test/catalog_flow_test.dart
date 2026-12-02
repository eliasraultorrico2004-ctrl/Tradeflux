import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradeflux/app.dart';

import 'support/phone.dart';

void main() {
  testWidgets('La búsqueda y la categoría se aplican juntas', (tester) async {
    configurePhone(tester);
    await tester.pumpWidget(const TradefluxApp());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Silla');
    await tester.pumpAndSettle();
    expect(find.text('Silla de escritorio'), findsOneWidget);
    expect(find.text('Audífonos inalámbricos'), findsNothing);

    // Seleccionar una categoría incompatible debe mostrar un estado vacío,
    // sin perder la búsqueda cuando se vuelve a la categoría Todas.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tecnología'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No encontramos productos.'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Todas'));
    await tester.pumpAndSettle();
    expect(find.text('Silla de escritorio'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('El detalle conserva el producto y permite volver al catálogo', (
    tester,
  ) async {
    configurePhone(tester);
    await tester.pumpWidget(const TradefluxApp());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Audífonos inalámbricos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audífonos inalámbricos'));
    await tester.pumpAndSettle();

    expect(find.text('Detalle del producto'), findsOneWidget);
    expect(find.text('Audífonos inalámbricos'), findsOneWidget);
    expect(find.text('Bs 180'), findsOneWidget);
    expect(find.textContaining('no está a la venta'), findsOneWidget);

    // Usar el botón Material de la aplicación evita que el helper pageBack
    // busque un botón de otra biblioteca visual en esta versión de Flutter.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    // El catálogo conserva el desplazamiento, por lo que su encabezado puede
    // quedar fuera de pantalla al volver. La barra de la app sigue visible.
    expect(find.text('tradeflux'), findsOneWidget);
    expect(find.text('Detalle del producto'), findsNothing);
    expect(find.text('Audífonos inalámbricos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
