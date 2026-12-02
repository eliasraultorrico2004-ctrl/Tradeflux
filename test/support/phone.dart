import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Ajusta tamaño, letra y teclado; restaura todo al terminar cada prueba para
/// que las condiciones de un escenario no se filtren al siguiente.
void configurePhone(
  WidgetTester tester, {
  Size size = const Size(400, 900),
  double textScale = 1,
  double keyboard = 0,
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewInsets();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

/// Pulsa una pestaña sin confundir su etiqueta con títulos del contenido.
Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(NavigationDestination, label));
  await tester.pumpAndSettle();
}
