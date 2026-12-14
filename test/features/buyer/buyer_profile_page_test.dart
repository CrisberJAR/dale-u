import 'dart:async';

import 'package:dale_u/core/error/auth_failure.dart';
import 'package:dale_u/core/error/result.dart';
import 'package:dale_u/core/theme/dale_u_theme.dart';
import 'package:dale_u/core/theme/look_store.dart';
import 'package:dale_u/core/theme/look_view_model.dart';
import 'package:dale_u/features/auth/domain/entities/user_session.dart';
import 'package:dale_u/features/auth/domain/repositories/auth_repository.dart';
import 'package:dale_u/features/auth/domain/usecases/observe_auth_state.dart';
import 'package:dale_u/features/auth/domain/usecases/sign_in_with_google.dart';
import 'package:dale_u/features/auth/domain/usecases/sign_out.dart';
import 'package:dale_u/features/auth/presentation/viewmodels/auth_view_model.dart';
import 'package:dale_u/features/buyer/data/buyer_remote_datasource.dart';
import 'package:dale_u/features/buyer/data/linked_account_store.dart';
import 'package:dale_u/features/buyer/domain/buyer_exception.dart';
import 'package:dale_u/features/buyer/domain/linked_account.dart';
import 'package:dale_u/features/buyer/presentation/pages/buyer_home_page.dart';
import 'package:dale_u/features/buyer/presentation/viewmodels/buyer_view_model.dart';
import 'package:dale_u/features/client/domain/entities/client.dart';
import 'package:dale_u/features/inbox/data/pan_inbox_remote.dart';
import 'package:dale_u/features/inbox/domain/pan_request.dart';
import 'package:dale_u/features/ledger/domain/entities/movement.dart';
import 'package:dale_u/features/ledger/domain/entities/movement_kind.dart';
import 'package:dale_u/features/notice/data/notice_remote.dart';
import 'package:dale_u/features/notice/domain/vendor_notice.dart';
import 'package:dale_u/features/notice/presentation/viewmodels/buyer_notice_view_model.dart';
import 'package:dale_u/features/proximity/data/push_registrar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Auth implements AuthRepository {
  final _controller = StreamController<UserSession?>.broadcast();
  UserSession? _session = const UserSession(
    uid: 'buyer1',
    email: 'rosa@example.com',
    displayName: 'Rosa Pérez',
  );

  @override
  Stream<UserSession?> observeAuthState() async* {
    yield _session;
    yield* _controller.stream;
  }

  @override
  Future<Result<UserSession>> signInWithGoogle() async {
    return const Err(AuthFailure.unknown());
  }

  @override
  Future<Result<void>> signOut() async {
    _session = null;
    _controller.add(null);
    return const Ok<void>(null);
  }
}

class _FakeInbox implements PanInboxRemote {
  final sent = <PanRequest>[];
  final own = <String, StreamController<PanRequest?>>{};
  bool fail = false;

  StreamController<PanRequest?> _own(String vendorUid) => own.putIfAbsent(
    vendorUid,
    () => StreamController<PanRequest?>.broadcast(),
  );

  @override
  Future<void> send({
    required String vendorUid,
    required String buyerUid,
    required String clientId,
    required String clientName,
    String note = '',
    int? amountCents,
  }) async {
    if (fail) {
      throw const BuyerException('Sin señal. Inténtalo en un momento.');
    }
    final request = PanRequest(
      buyerUid: buyerUid,
      clientId: clientId,
      clientName: clientName,
      createdAt: DateTime(2026, 12, 14, 7, 30),
      note: note,
      amountCents: amountCents,
    );
    sent.add(request);
    _own(vendorUid).add(request);
  }

  @override
  Stream<PanRequest?> watchOwn({
    required String vendorUid,
    required String buyerUid,
  }) => _own(vendorUid).stream;

  @override
  Stream<List<PanRequest>> watch(String vendorUid) =>
      Stream<List<PanRequest>>.value(const []);

  @override
  Future<void> markSeen({
    required String vendorUid,
    required String buyerUid,
  }) async => _own(vendorUid).add(null);
}

class _FakeBuyerRemote implements BuyerRemoteDataSource {
  final invites = <String, InviteLookup>{};
  final clients = <String, Client>{};
  final movements = <String, List<Movement>>{};
  final links = <String, LinkedAccount>{};
  final vendorNames = <String, String>{};
  final claimed = <String>[];
  final linkedClients = <String>[];
  bool linksFail = false;

  static String key(String vendorUid, String clientId) =>
      '$vendorUid/$clientId';

  @override
  Future<InviteLookup?> fetchInvite(String code) async => invites[code];

  @override
  Future<void> claimAndLink({
    required String code,
    required String buyerUid,
    required LinkedAccount account,
  }) async {
    claimed.add(code);
    linkedClients.add(key(account.vendorUid, account.clientId));
    links[account.id] = account;
  }

  @override
  Future<Client?> fetchClient({
    required String vendorUid,
    required String clientId,
  }) async => clients[key(vendorUid, clientId)];

  @override
  Future<List<Movement>> fetchMovements({
    required String vendorUid,
    required String clientId,
    int? limit,
  }) async => movements[key(vendorUid, clientId)] ?? const [];

  @override
  Future<String> fetchVendorName(String vendorUid) async {
    return vendorNames[vendorUid] ?? '';
  }

  @override
  Future<List<LinkedAccount>> fetchLinks(String buyerUid) async {
    if (linksFail) {
      throw const BuyerException('Sin señal. Inténtalo en un momento.');
    }
    return links.values.toList(growable: false);
  }

  @override
  Future<void> saveLink({
    required String buyerUid,
    required LinkedAccount account,
  }) async {
    if (linksFail) {
      throw const BuyerException('Sin señal. Inténtalo en un momento.');
    }
    links[account.id] = account;
  }

  @override
  Future<void> removeLink({
    required String buyerUid,
    required LinkedAccount account,
  }) async {
    links.remove(account.id);
  }

  @override
  Future<void> ensureVendorMarker({
    required String buyerUid,
    required LinkedAccount account,
  }) async {}
}

Client _client({
  required String vendorUid,
  required String id,
  required String name,
  bool active = true,
}) {
  return Client(
    id: id,
    vendorUid: vendorUid,
    name: name,
    phone: '',
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
    pendingSync: false,
    active: active,
    inviteCode: 'ABC23X',
    linkedUid: 'buyer1',
  );
}

Movement _fiado({
  required String vendorUid,
  required String clientId,
  required int amount,
}) {
  return Movement(
    id: 'mov-$vendorUid-$clientId',
    vendorUid: vendorUid,
    clientId: clientId,
    kind: MovementKind.fiado,
    amountCents: amount,
    occurredAt: DateTime(2026, 8, 1),
    createdAt: DateTime(2026, 8, 1),
    pendingSync: false,
  );
}


_FakeBuyerRemote _linkedRemote() {
  final remote = _FakeBuyerRemote();
  const account = LinkedAccount(
    vendorUid: 'vendor1',
    clientId: 'client-aa',
    vendorName: 'Panadería Don José',
  );
  remote.links[account.id] = account;
  remote.clients['vendor1/client-aa'] = _client(
    vendorUid: 'vendor1',
    id: 'client-aa',
    name: 'Rosa',
  );
  remote.movements['vendor1/client-aa'] = [
    _fiado(vendorUid: 'vendor1', clientId: 'client-aa', amount: 2450),
  ];
  return remote;
}

Future<AuthViewModel> _open(
  WidgetTester tester, {
  bool linked = true,
  _FakeBuyerRemote? remote,
  _FakeInbox? inbox,
  BuyerNoticeViewModel? notices,
}) async {
  tester.view.physicalSize = const Size(1080, 2280);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final repository = _Auth();
  final observe = ObserveAuthState(repository);
  final auth = AuthViewModel(
    observeAuthState: observe,
    signInWithGoogle: SignInWithGoogle(repository),
    signOutUseCase: SignOut(repository),
  );
  final buyer = BuyerViewModel(
    observeAuthState: observe,
    store: LinkedAccountStore.memory(),
    remote: remote ?? (linked ? _linkedRemote() : _FakeBuyerRemote()),
    inbox: inbox ?? _FakeInbox(),
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthViewModel>.value(value: auth),
        ChangeNotifierProvider<BuyerViewModel>.value(value: buyer),
        ChangeNotifierProvider<LookViewModel>(
          create: (_) => LookViewModel(store: LookStore.memory()),
        ),
        ChangeNotifierProvider<BuyerNoticeViewModel>(
          create: (_) => notices ?? BuyerNoticeViewModel.idle(),
        ),
        Provider<PushRegistrar?>.value(value: null),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: daleUTheme(),
        home: Consumer<AuthViewModel>(
          builder: (_, auth, _) => auth.session == null
              ? const Scaffold(body: Text('ENTRADA'))
              : const BuyerHomePage(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return auth;
}

class _FakeNotices implements NoticeRemote {
  @override
  Future<int> sendToBuyers({
    required String vendorUid,
    required String vendorName,
    required String body,
    required List<String> buyerUids,
  }) async => 0;

  @override
  Stream<List<VendorNotice>> watchBuyer(String buyerUid) => Stream.value([
    VendorNotice(
      vendorUid: 'vendor1',
      vendorName: 'Panadería Don José',
      body: 'Hoy no hay pan',
      createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
    ),
  ]);

  @override
  Future<void> remove({
    required String buyerUid,
    required String vendorUid,
  }) async {}
}

BuyerNoticeViewModel _withNotice() => BuyerNoticeViewModel(
  observeAuthState: ObserveAuthState(_Auth()),
  remote: _FakeNotices(),
);

Future<void> _openProfile(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Mi perfil'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la principal no muestra las opciones de cuenta', (tester) async {
    await _open(tester);
    expect(find.text('Debes S/ 24.50 en total'), findsOneWidget);
    expect(find.text('Ver panadero'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsNothing);
    expect(find.text('Política de privacidad'), findsNothing);
    expect(find.text('Eliminar mi cuenta'), findsNothing);
    expect(find.text('Agregar otro vendedor'), findsNothing);

    await _openProfile(tester);
    expect(find.text('rosa@example.com'), findsOneWidget);
    expect(find.text('Agregar otro vendedor'), findsOneWidget);
    expect(find.text('Política de privacidad'), findsOneWidget);
    expect(find.text('Eliminar mi cuenta'), findsOneWidget);
  });

  testWidgets('sin vendedor también se llega al perfil', (tester) async {
    await _open(tester, linked: false);
    await _openProfile(tester);
    expect(find.text('Cerrar sesión'), findsOneWidget);
    expect(find.text('Agregar otro vendedor'), findsNothing);
  });

  testWidgets('cambiar diseño se ve al momento', (tester) async {
    await _open(tester);
    await _openProfile(tester);
    final before = find.text('Cálido').evaluate().isNotEmpty;
    await tester.tap(find.text('Cambiar diseño'));
    await tester.pumpAndSettle();
    expect(find.text(before ? 'Original' : 'Cálido'), findsOneWidget);
  });

  testWidgets('cerrar sesión no deja el perfil encima de la entrada', (
    tester,
  ) async {
    await _open(tester);
    await _openProfile(tester);
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('ENTRADA'), findsOneWidget);
    expect(find.text('Mi perfil'), findsNothing);
  });

  testWidgets('eliminar la cuenta pide confirmar y vuelve a la entrada', (
    tester,
  ) async {
    final auth = await _open(tester);
    final deleted = <String>[];
    auth.deleteAccountAction = (uid) async => deleted.add(uid);
    await _openProfile(tester);

    await tester.tap(find.text('Eliminar mi cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(deleted, isEmpty);
    expect(find.text('Mi perfil'), findsOneWidget);

    await tester.tap(find.text('Eliminar mi cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(deleted, ['buyer1']);
    expect(find.text('ENTRADA'), findsOneWidget);
    expect(find.text('Mi perfil'), findsNothing);
  });

  testWidgets('agregar vendedor vuelve a la principal', (tester) async {
    final remote = _linkedRemote();
    remote.invites['XYZ99K'] = const InviteLookup(
      vendorUid: 'vendor2',
      clientId: 'client-bb',
      active: true,
      linkedUid: '',
      vendorName: 'Pan de Ana',
    );
    remote.clients['vendor2/client-bb'] = _client(
      vendorUid: 'vendor2',
      id: 'client-bb',
      name: 'Rosa',
    );
    await _open(tester, remote: remote);
    await _openProfile(tester);
    await tester.tap(find.text('Agregar otro vendedor'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'XYZ99K');
    await tester.tap(find.text('Vincular'));
    await tester.pumpAndSettle();
    expect(find.text('Con 2 vendedores'), findsOneWidget);
    expect(find.text('Pan de Ana'), findsOneWidget);
    expect(find.text('Mi perfil'), findsNothing);
  });

  testWidgets('pide pan con detalle, lo ve pendiente y lo cancela', (
    tester,
  ) async {
    final inbox = _FakeInbox();
    await _open(tester, inbox: inbox);
    await tester.tap(find.text('Déjame pan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '5 francés');
    await tester.enterText(find.byType(TextField).last, '0');
    await tester.tap(find.text('Enviar pedido'));
    await tester.pumpAndSettle();
    expect(inbox.sent, isEmpty);
    expect(find.textContaining('Escribe un monto'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '3');
    await tester.tap(find.text('Enviar pedido'));
    await tester.pumpAndSettle();
    expect(inbox.sent.single.amountCents, 300);
    expect(find.text('Pediste: 5 francés · S/ 3.00'), findsOneWidget);
    expect(find.text('Cambiar'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pediste'), findsNothing);
    expect(find.text('Déjame pan'), findsOneWidget);
  });

  testWidgets('pan sin llenar nada también se envía', (tester) async {
    final inbox = _FakeInbox();
    await _open(tester, inbox: inbox);
    await tester.tap(find.text('Déjame pan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar pedido'));
    await tester.pumpAndSettle();
    expect(inbox.sent.single.note, isEmpty);
    expect(inbox.sent.single.amountCents, isNull);
    expect(find.text('Pediste pan'), findsOneWidget);
  });

  testWidgets('el aviso se ve al entrar y queda en la campana', (
    tester,
  ) async {
    await _open(tester, notices: _withNotice());
    expect(find.text('Hoy no hay pan'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.byTooltip('Avisos'));
    await tester.pumpAndSettle();
    expect(find.text('Hoy no hay pan'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Hoy no hay pan'), findsNothing);
    expect(find.text('1'), findsNothing);
  });
}
