import 'package:dale_u/features/inbox/domain/pan_request.dart';

abstract class PanInboxRemote {
  Future<void> send({
    required String vendorUid,
    required String buyerUid,
    required String clientId,
    required String clientName,
    String note = '',
    int? amountCents,
  });

  Stream<List<PanRequest>> watch(String vendorUid);

  /// El pedido pendiente de este comprador. Null si no hay o ya se entregó.
  Stream<PanRequest?> watchOwn({
    required String vendorUid,
    required String buyerUid,
  });

  /// Entregado (o cancelado por el comprador): se borra el recado. No se archiva.
  Future<void> markSeen({
    required String vendorUid,
    required String buyerUid,
  });
}
