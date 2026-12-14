import 'dart:async';

import 'package:dale_u/core/security/input_sanitizer.dart';
import 'package:dale_u/features/auth/domain/entities/user_session.dart';
import 'package:dale_u/features/auth/domain/usecases/observe_auth_state.dart';
import 'package:dale_u/features/notice/data/notice_read_store.dart';
import 'package:dale_u/features/notice/data/notice_remote.dart';
import 'package:dale_u/features/notice/domain/vendor_notice.dart';
import 'package:flutter/foundation.dart';

/// Avisos del vendedor. Queda el último de cada uno hasta que el comprador
/// lo borra o pasa una semana: un "hoy no hay pan" viejo solo confunde.
class BuyerNoticeViewModel extends ChangeNotifier {
  BuyerNoticeViewModel({
    required ObserveAuthState observeAuthState,
    required NoticeRemote this.remote,
    NoticeReadStore? readStore,
    this.now = DateTime.now,
  }) : _reads = readStore ?? NoticeReadStore.memory() {
    _authSubscription = observeAuthState().listen(_onAuth);
  }

  BuyerNoticeViewModel.idle()
    : remote = null,
      now = DateTime.now,
      _reads = NoticeReadStore.memory();

  static const keepFor = Duration(days: 7);

  final NoticeRemote? remote;
  final DateTime Function() now;
  final NoticeReadStore _reads;
  StreamSubscription<UserSession?>? _authSubscription;
  StreamSubscription<List<VendorNotice>>? _watchSub;

  String? _buyerUid;
  List<VendorNotice> _notices = const [];

  /// Todos los de la última semana, leídos o no.
  List<VendorNotice> get notices => _notices;

  List<VendorNotice> get unread => _notices.where(isUnread).toList();

  bool isUnread(VendorNotice notice) {
    final uid = _buyerUid;
    if (uid == null) return false;
    return notice.createdAt.millisecondsSinceEpoch >
        _reads.lastRead(buyerUid: uid, vendorUid: notice.vendorUid);
  }

  void _onAuth(UserSession? session) {
    _buyerUid = InputSanitizer.uid(session?.uid);
    unawaited(_watchSub?.cancel());
    _watchSub = null;
    _notices = const [];
    notifyListeners();
    final uid = _buyerUid;
    final cloud = remote;
    if (uid == null || cloud == null) return;
    _watchSub = cloud.watchBuyer(uid).listen(
      (items) {
        final limit = now().subtract(keepFor);
        _notices = [
          for (final item in items)
            if (item.createdAt.isAfter(limit)) item,
        ];
        notifyListeners();
      },
      onError: (Object error, StackTrace stack) {
        debugPrint('Notice watch failed: ${error.runtimeType}');
        debugPrint('$stack');
      },
    );
  }

  /// "Entendido": deja de resaltar, pero sigue en Avisos.
  Future<void> markRead(VendorNotice notice) async {
    final uid = _buyerUid;
    if (uid == null || !isUnread(notice)) return;
    await _reads.save(
      buyerUid: uid,
      vendorUid: notice.vendorUid,
      millis: notice.createdAt.millisecondsSinceEpoch,
    );
    notifyListeners();
  }

  Future<void> markAllRead() async {
    for (final notice in unread) {
      await markRead(notice);
    }
  }

  Future<void> remove(VendorNotice notice) async {
    final uid = _buyerUid;
    final cloud = remote;
    if (uid == null || cloud == null) return;
    _notices = _notices
        .where((item) => item.vendorUid != notice.vendorUid)
        .toList();
    notifyListeners();
    await cloud.remove(buyerUid: uid, vendorUid: notice.vendorUid);
  }

  @override
  void dispose() {
    unawaited(_authSubscription?.cancel());
    unawaited(_watchSub?.cancel());
    super.dispose();
  }
}
