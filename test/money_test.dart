import 'package:flutter_test/flutter_test.dart';
import 'package:tradeflux/core/money.dart';

void main() {
  test('Acepta bolivianos con punto o coma sin redondear centavos', () {
    expect(parseBolivianos('125,50'), 12550);
    expect(parseBolivianos(' 125.5 '), 12550);
    expect(parseBolivianos('0,01'), 1);
    expect(parseBolivianos('180'), 18000);
    expect(formatBolivianos(12550), 'Bs 125,50');
    expect(formatBolivianos(18000), 'Bs 180');
  });
  test('Rechaza precios ambiguos, cero, negativos y fracciones de centavo', () {
    for (final input in [
      '',
      '0',
      '0,00',
      '-5',
      '1.234',
      '1e3',
      'NaN',
      '1,234.56',
      '9999999999',
    ]) {
      expect(parseBolivianos(input), isNull, reason: input);
    }
  });
}
