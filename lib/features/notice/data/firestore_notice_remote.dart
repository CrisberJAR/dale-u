import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dale_u/core/error/notice_exception.dart';
import 'package:dale_u/core/security/input_sanitizer.dart';
import 'package:dale_u/core/time/peru_time.dart';
import 'package:dale_u/features/notice/data/notice_remote.dart';
import 'package:dale_u/features/notice/domain/vendor_notice.dart';
import 'package:flutter/foundation.dart';

class FirestoreNoticeRemote implements NoticeRemote {
  FirestoreNoticeRemote({FirebaseFirestore? firestore})
    : firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore firestore;
  static const _timeout = Duration(seconds: 20);
  static const _parallel = 10;
  static const _offline =
      'Sin señal. El aviso saldrá solo cuando vuelva el internet.';

  @override
  Future<int> sendToBuyers({
    required String vendorUid,
    required String vendorName,
    required String body,
    required List<String> buyerUids,
  }) async {
    final vendor = InputSanitizer.uid(vendorUid);
    final name = InputSanitizer.displayName(vendorName);
    final text = InputSanitizer.notice(body);
    if (vendor == null || text == null) {
      throw const NoticeException('No se pudo enviar el aviso.');
    }
    final buyers = <String>{};
    for (final raw in buyerUids) {
      final id = InputSanitizer.uid(raw);
      if (id != null) buyers.add(id);
    }
    if (buyers.isEmpty) {
      throw const NoticeException(
        'Nadie tiene la app vinculada todavía.',
      );
    }
    final payload = <String, Object>{
      'vendorUid': vendor,
      'vendorName': name,
      'body': text,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
      'seen': false,
    };
    // Uno por uno, no en lote: las reglas revisan cada vínculo y Firestore
    // corta un lote a las 20 consultas. Además, si un cliente ya no está
    // vinculado, los demás igual reciben su aviso.
    final ids = buyers.toList();
    var delivered = 0;
    String? problem;
    for (var i = 0; i < ids.length; i += _parallel) {
      final end = i + _parallel > ids.length ? ids.length : i + _parallel;
      final results = await Future.wait([
        for (final buyer in ids.sublist(i, end))
          _sendOne(buyer, vendor, payload),
      ]);
      for (final error in results) {
        if (error == null) {
          delivered++;
        } else {
          problem = error;
        }
      }
    }
    if (delivered == 0) {
      throw NoticeException(problem ?? 'No se pudo enviar el aviso.');
    }
    return delivered;
  }

  /// Null si llegó; si no, el motivo para mostrar.
  Future<String?> _sendOne(
    String buyer,
    String vendor,
    Map<String, Object> payload,
  ) async {
    try {
      await _doc(buyer, vendor).set(payload).timeout(_timeout);
      return null;
    } on TimeoutException {
      return _offline;
    } on FirebaseException catch (error) {
      debugPrint('Send notice failed: ${error.code}');
      return _map(error);
    }
  }

  @override
  Stream<List<VendorNotice>> watchBuyer(String buyerUid) {
    final buyer = InputSanitizer.uid(buyerUid);
    if (buyer == null) return Stream<List<VendorNotice>>.value(const []);
    return firestore
        .collection('buyers')
        .doc(buyer)
        .collection('alerts')
        .snapshots()
        .map((snapshot) {
          final notices = <VendorNotice>[];
          for (final doc in snapshot.docs) {
            final parsed = _from(doc.id, doc.data());
            if (parsed != null) notices.add(parsed);
          }
          notices.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return notices;
        });
  }

  @override
  Future<void> remove({
    required String buyerUid,
    required String vendorUid,
  }) async {
    final buyer = InputSanitizer.uid(buyerUid);
    final vendor = InputSanitizer.uid(vendorUid);
    if (buyer == null || vendor == null) return;
    try {
      await _doc(buyer, vendor).delete().timeout(_timeout);
    } on TimeoutException {
      debugPrint('Remove notice queued: offline');
    } on FirebaseException catch (error) {
      debugPrint('Remove notice failed: ${error.code}');
    }
  }

  DocumentReference<Map<String, dynamic>> _doc(String buyer, String vendor) {
    return firestore
        .collection('buyers')
        .doc(buyer)
        .collection('alerts')
        .doc(vendor);
  }

  VendorNotice? _from(String id, Map<String, dynamic> data) {
    if (data['seen'] == true) return null;
    final vendor = InputSanitizer.uid(data['vendorUid'] as String?) ??
        InputSanitizer.uid(id);
    final created = _asMillis(data['createdAt']);
    final body = InputSanitizer.notice(data['body'] as String?);
    if (vendor == null || created == null || body == null) return null;
    return VendorNotice(
      vendorUid: vendor,
      vendorName: InputSanitizer.displayName(data['vendorName'] as String?),
      body: body,
      createdAt: fromEpochMillis(created),
    );
  }

  int? _asMillis(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }

  String _map(FirebaseException error) {
    switch (error.code) {
      case 'permission-denied':
        return 'No se pudo avisar. ¿El cliente sigue vinculado?';
      case 'unavailable':
      case 'deadline-exceeded':
        return _offline;
      default:
        return 'No se pudo enviar el aviso (${error.code}).';
    }
  }
}
