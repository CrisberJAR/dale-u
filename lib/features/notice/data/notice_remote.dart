import 'package:dale_u/features/notice/domain/vendor_notice.dart';

abstract class NoticeRemote {
  /// Devuelve a cuántos compradores les llegó.
  Future<int> sendToBuyers({
    required String vendorUid,
    required String vendorName,
    required String body,
    required List<String> buyerUids,
  });

  Stream<List<VendorNotice>> watchBuyer(String buyerUid);

  /// El comprador lo quita de su lista.
  Future<void> remove({
    required String buyerUid,
    required String vendorUid,
  });
}
