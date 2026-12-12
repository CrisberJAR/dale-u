import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dale_u/core/database/app_database.dart';
import 'package:dale_u/features/auth/data/gateways/google_sign_in_gateway.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Elimina la cuenta desde el teléfono (sin Cloud Functions, plan gratuito).
///
/// 1. Vuelve a pedir la cuenta de Google: Firebase solo borra un usuario
///    con inicio de sesión reciente.
/// 2. Borra lo de comprador y lo de vendedor que las reglas le dejan.
/// 3. Borra `users/{uid}` (al final: las reglas del vendedor lo necesitan).
/// 4. Borra el usuario de Firebase Auth y lo guardado en el teléfono.
class AccountDeletionService {
  AccountDeletionService({
    required this.database,
    required this.preferences,
    required this.googleSignIn,
    FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
  }) : _auth = firebaseAuth ?? FirebaseAuth.instance,
       _db = firestore ?? FirebaseFirestore.instance;

  final AppDatabase database;
  final SharedPreferences preferences;
  final GoogleSignInGateway googleSignIn;
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  static const _batchLimit = 400;
  static const _timeout = Duration(seconds: 30);

  /// Lanza [AccountDeletionException] con un mensaje para mostrar.
  Future<void> deleteAccount(String uid) async {
    final user = _auth.currentUser;
    if (user == null || user.uid != uid) {
      throw const AccountDeletionException(
        'Vuelve a iniciar sesión e inténtalo de nuevo.',
      );
    }
    await _reauthenticate(user);
    try {
      await _eraseBuyerData(uid);
      await _eraseVendorData(uid);
      await _deleteAll(await _refs(_db.collection('users/$uid/devices')));
      await _db.doc('users/$uid').delete().timeout(_timeout);
      await user.delete();
    } catch (error, stack) {
      debugPrint('Account deletion failed: ${error.runtimeType}');
      debugPrint('$stack');
      throw const AccountDeletionException(
        'No se pudo eliminar la cuenta. Revisa la señal e inténtalo de nuevo.',
      );
    }
    await database.eraseVendor(uid);
    await preferences.clear();
    try {
      await googleSignIn.signOut();
    } catch (_) {
      // La cuenta ya no existe: cerrar Google es solo cortesía.
    }
  }

  Future<void> _reauthenticate(User user) async {
    try {
      final account = await googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AccountDeletionException(
          'No se pudo confirmar tu cuenta. Inténtalo de nuevo.',
        );
      }
      await user.reauthenticateWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    } on AccountDeletionException {
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw AccountDeletionException(
        error.code == 'user-mismatch'
            ? 'Elige la misma cuenta de Google con la que entraste.'
            : 'No se pudo confirmar tu cuenta. Inténtalo de nuevo.',
      );
    } catch (_) {
      throw const AccountDeletionException(
        'Para eliminar la cuenta, confirma tu cuenta de Google.',
      );
    }
  }

  /// Comprador: suelta sus fichas (la deuda queda con el vendedor) y borra
  /// su libreta, avisos y pedidos de pan.
  Future<void> _eraseBuyerData(String uid) async {
    final markers = await _refs(_db.collection('buyers/$uid/vendors'));
    for (final marker in markers) {
      final vendorUid = marker.id;
      await _ignoreDenied(_db.doc('vendors/$vendorUid/inbox/$uid').delete());
      final markerData = (await marker.get().timeout(_timeout)).data();
      final clientId = markerData?['clientId'];
      if (clientId is! String) continue;
      await _ignoreDenied(_releaseClient(uid, vendorUid, clientId));
    }
    await _deleteAll([
      ...markers,
      ...await _refs(_db.collection('buyers/$uid/links')),
      ...await _refs(_db.collection('buyers/$uid/alerts')),
    ]);
  }

  Future<void> _releaseClient(
    String uid,
    String vendorUid,
    String clientId,
  ) async {
    final clientRef = _db.doc('vendors/$vendorUid/clients/$clientId');
    final client = await clientRef.get().timeout(_timeout);
    final data = client.data();
    if (data == null || data['linkedUid'] != uid) return;
    final batch = _db.batch()
      ..update(clientRef, {
        'linkedUid': '',
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      });
    final code = data['inviteCode'];
    if (code is String && code.isNotEmpty) {
      final invite = await _db.doc('invites/$code').get().timeout(_timeout);
      if (invite.data()?['linkedUid'] == uid) {
        batch.update(invite.reference, {'linkedUid': ''});
      }
    }
    await batch.commit().timeout(_timeout);
  }

  /// Vendedor: clientes con sus movimientos, pedidos, ruta, códigos y
  /// enlaces. Un comprador no tiene nada de esto: todo vuelve vacío.
  Future<void> _eraseVendorData(String uid) async {
    QuerySnapshot<Map<String, dynamic>> clients;
    try {
      clients = await _db
          .collection('vendors/$uid/clients')
          .get()
          .timeout(_timeout);
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
      return;
    }
    final refs = <DocumentReference<Map<String, dynamic>>>[];
    for (final client in clients.docs) {
      refs.addAll(await _refs(client.reference.collection('movements')));
      // Las reglas no dejan listar invitaciones: se va por el código.
      final code = client.data()['inviteCode'];
      if (code is String && code.isNotEmpty) {
        final invite = await _db.doc('invites/$code').get().timeout(_timeout);
        if (invite.data()?['vendorUid'] == uid) refs.add(invite.reference);
      }
    }
    refs
      ..addAll(clients.docs.map((doc) => doc.reference))
      ..addAll(await _refs(_db.collection('vendors/$uid/inbox')));
    // Enlaces del estado de cuenta: nadie los lee desde la app; el token
    // quedó guardado en este teléfono.
    // Uno por uno: si alguno ya no existe, las reglas lo rechazan.
    for (final key in preferences.getKeys()) {
      if (!key.startsWith('statement.$uid.')) continue;
      final token = preferences.getString(key);
      if (token != null && token.isNotEmpty) {
        await _ignoreDenied(_db.doc('statementLinks/$token').delete());
      }
    }
    await _deleteAll(refs);
    await _ignoreDenied(_db.doc('vendors/$uid/presence/current').delete());
    await _ignoreDenied(_db.doc('vendors/$uid').delete());
  }

  Future<List<DocumentReference<Map<String, dynamic>>>> _refs(
    Query<Map<String, dynamic>> query,
  ) async {
    try {
      final snapshot = await query.get().timeout(_timeout);
      return snapshot.docs.map((doc) => doc.reference).toList();
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') return const [];
      rethrow;
    }
  }

  Future<void> _deleteAll(List<DocumentReference<Object?>> refs) async {
    for (var i = 0; i < refs.length; i += _batchLimit) {
      final batch = _db.batch();
      for (final ref in refs.skip(i).take(_batchLimit)) {
        batch.delete(ref);
      }
      await batch.commit().timeout(_timeout);
    }
  }

  /// Lo que ya no es suyo (ficha desvinculada, ruta ajena) se salta.
  Future<void> _ignoreDenied(Future<void> action) async {
    try {
      await action.timeout(_timeout);
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied' && error.code != 'not-found') {
        rethrow;
      }
    }
  }
}

class AccountDeletionException implements Exception {
  const AccountDeletionException(this.message);

  final String message;

  @override
  String toString() => message;
}
