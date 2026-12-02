/// Mensaje local de demostración. No se transmite a otro usuario.
class DemoMessage {
  const DemoMessage({
    required this.text,
    required this.isFromMe,
    required this.sentAt,
  });

  final String text;
  final bool isFromMe;
  final DateTime sentAt;
}
