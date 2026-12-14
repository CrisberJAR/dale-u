import 'dart:async';

import 'package:dale_u/core/error/auth_failure.dart';
import 'package:dale_u/core/error/result.dart';
import 'package:dale_u/features/auth/domain/entities/user_session.dart';
import 'package:dale_u/features/auth/domain/repositories/auth_repository.dart';
import 'package:dale_u/features/auth/domain/usecases/observe_auth_state.dart';
import 'package:dale_u/features/notice/data/notice_read_store.dart';
import 'package:dale_u/features/notice/data/notice_remote.dart';
import 'package:dale_u/features/notice/domain/vendor_notice.dart';
import 'package:dale_u/features/notice/presentation/viewmodels/buyer_notice_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuth implements AuthRepository {
  @override
  Stream<UserSession?> observeAuthState() {
    return Stream.value(
      const UserSession(uid: 'buyer1', email: 'a@b.com', displayName: 'Ander'),
    );
  }

  @override
  Future<Result<UserSession>> signInWithGoogle() async {
    return const Err(AuthFailure.unknown());
  }

  @override
  Future<Result<void>> signOut() async => const Ok<void>(null);
}

class _FakeNotice implements NoticeRemote {
  final controller = StreamController<List<VendorNotice>>.broadcast();
  final seen = <String>[];

  @override
  Future<int> sendToBuyers({
    required String vendorUid,
    required String vendorName,
    required String body,
    required List<String> buyerUids,
  }) async => buyerUids.length;

  @override
  Stream<List<VendorNotice>> watchBuyer(String buyerUid) => controller.stream;

  @override
  Future<void> remove({
    required String buyerUid,
    required String vendorUid,
  }) async {
    seen.add('$buyerUid/$vendorUid');
  }
}

VendorNotice _notice({DateTime? at}) {
  return VendorNotice(
    vendorUid: 'vendor1',
    vendorName: 'Ana',
    body: 'Hoy no hay pan',
    createdAt: at ?? DateTime(2026, 9, 2, 8),
  );
}

Future<void> _pump() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

void main() {
  late _FakeNotice remote;
  late NoticeReadStore reads;

  BuyerNoticeViewModel build() => BuyerNoticeViewModel(
    observeAuthState: ObserveAuthState(_FakeAuth()),
    remote: remote,
    readStore: reads,
    now: () => DateTime(2026, 9, 2, 12),
  );

  setUp(() {
    remote = _FakeNotice();
    reads = NoticeReadStore.memory();
  });

  test('Entendido deja de resaltarlo pero sigue en Avisos', () async {
    final viewModel = build();
    await _pump();
    remote.controller.add([_notice()]);
    await _pump();
    expect(viewModel.unread.single.headline, 'Ana avisa');

    await viewModel.markRead(viewModel.unread.single);
    expect(viewModel.unread, isEmpty);
    expect(viewModel.notices.single.body, 'Hoy no hay pan');
    expect(remote.seen, isEmpty);
    viewModel.dispose();

    // Al reabrir la app no vuelve a salir como nuevo.
    final reopened = build();
    await _pump();
    remote.controller.add([_notice()]);
    await _pump();
    expect(reopened.unread, isEmpty);

    // Uno más nuevo del mismo vendedor sí.
    remote.controller.add([_notice(at: DateTime(2026, 9, 2, 11))]);
    await _pump();
    expect(reopened.unread, hasLength(1));
    reopened.dispose();
  });

  test('borrar lo quita de la nube', () async {
    final viewModel = build();
    await _pump();
    remote.controller.add([_notice()]);
    await _pump();
    await viewModel.remove(viewModel.notices.single);
    expect(viewModel.notices, isEmpty);
    expect(remote.seen, ['buyer1/vendor1']);
    viewModel.dispose();
  });

  test('uno de hace más de una semana no se muestra', () async {
    final viewModel = build();
    await _pump();
    remote.controller.add([_notice(at: DateTime(2026, 8, 20))]);
    await _pump();
    expect(viewModel.notices, isEmpty);
    viewModel.dispose();
  });
}
