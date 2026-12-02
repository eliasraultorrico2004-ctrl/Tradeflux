import 'package:material_ui/material_ui.dart';

/// Explica los límites de una acción de prueba en el lugar donde se realiza.
class PreviewNotice extends StatelessWidget {
  const PreviewNotice({
    super.key,
    this.text =
        'Vista previa: los cambios duran mientras la app permanece abierta.',
  });

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primaryContainer
          .withValues(alpha: .4),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline_rounded, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
