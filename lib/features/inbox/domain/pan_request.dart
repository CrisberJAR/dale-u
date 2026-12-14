import 'package:dale_u/core/format/money.dart';

/// Recado de pan. Un documento por comprador; no es un chat.
final class PanRequest {
  const PanRequest({
    required this.buyerUid,
    required this.clientId,
    required this.clientName,
    required this.createdAt,
    this.seen = false,
    this.note = '',
    this.amountCents,
  });

  final String buyerUid;
  final String clientId;
  final String clientName;
  final DateTime createdAt;
  final bool seen;

  /// Qué pan quiere. Opcional.
  final String note;

  /// Cuánto quiere gastar, en céntimos. Opcional.
  final int? amountCents;

  String get label {
    final name = clientName.trim();
    if (name.isEmpty) return 'Un cliente te pidió pan.';
    return '$name te pidió pan.';
  }

  /// "5 francés · S/ 3.00". Vacío si pidió sin detalles.
  String get detail {
    final cents = amountCents;
    return [
      if (note.isNotEmpty) note,
      if (cents != null) 'S/ ${formatSoles(cents)}',
    ].join(' · ');
  }

  /// Para decirlo en voz alta mientras el vendedor va en ruta.
  String get spokenLine {
    final cents = amountCents;
    final parts = [
      if (note.isNotEmpty) note,
      if (cents != null) spokenSoles(cents),
    ];
    if (parts.isEmpty) return label;
    return '${label.substring(0, label.length - 1)}: ${parts.join(', ')}.';
  }
}
