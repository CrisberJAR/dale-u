import 'package:dale_u/core/format/money.dart';

/// Texto del recordatorio de cobro que se comparte por WhatsApp con el PDF.
final class WhatsAppReminder {
  const WhatsAppReminder._();

  static String message({
    required String clientName,
    required String vendorName,
    required int balanceCents,
    String? link,
  }) {
    final firstName = clientName.trim().split(RegExp(r'\s+')).first;
    final from = vendorName.trim().isEmpty ? 'tu panadero' : vendorName.trim();
    final buffer = StringBuffer('Hola $firstName, te saluda $from. ');
    if (balanceCents > 0) {
      buffer.write(
        'Te recuerdo que tu saldo pendiente es de S/ ${formatSoles(balanceCents)}.',
      );
    } else if (balanceCents < 0) {
      buffer.write('Tienes S/ ${formatSoles(-balanceCents)} a tu favor.');
    } else {
      buffer.write('Estás al día, ¡gracias!');
    }
    if (link != null && link.isNotEmpty) {
      buffer.write(' Aquí puedes ver el detalle: $link');
    }
    if (balanceCents > 0) buffer.write(' ¡Gracias!');
    return buffer.toString();
  }
}
