/// Convierte bolivianos escritos con punto o coma a centavos, sin usar double.
/// Rechaza cero, negativos y más de dos decimales para no redondear un precio
/// distinto del que escribió la persona.
/// El límite técnico inicial admite hasta nueve dígitos en la parte entera,
/// tanto en la vista previa como en las publicaciones persistentes.
int? parseBolivianos(String value) {
  final normalized = value.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d{1,9}(?:\.\d{1,2})?$').hasMatch(normalized)) return null;
  final parts = normalized.split('.');
  final fraction = parts.length == 2 ? parts[1].padRight(2, '0') : '00';
  final centavos = int.parse(parts[0]) * 100 + int.parse(fraction);
  return centavos > 0 ? centavos : null;
}

/// Muestra los importes en bolivianos; conserva los centavos cuando existen.
String formatBolivianos(int centavos) {
  final whole = centavos ~/ 100;
  final fraction = centavos % 100;
  return fraction == 0
      ? 'Bs $whole'
      : 'Bs $whole,${fraction.toString().padLeft(2, '0')}';
}
