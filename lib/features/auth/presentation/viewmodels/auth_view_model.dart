import 'dart:async';

import 'package:dale_u/core/error/result.dart';
import 'package:dale_u/features/auth/domain/entities/user_session.dart';
import 'package:dale_u/features/auth/domain/usecases/observe_auth_state.dart';
import 'package:dale_u/features/auth/domain/usecases/sign_in_with_google.dart';
import 'package:dale_u/features/auth/domain/usecases/sign_out.dart';
import 'package:flutter/foundation.dart';

enum AuthStatus { unknown, unauthenticated, loading, authenticated }

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required ObserveAuthState observeAuthState,
    required this.signInWithGoogle,
    required this.signOutUseCase,
  }) {
    _subscription = observeAuthState().listen(_onAuthState);
  }

  final SignInWithGoogle signInWithGoogle;
  final SignOut signOutUseCase;
  late final StreamSubscription<UserSession?> _subscription;

  AuthStatus _status = AuthStatus.unknown;
  UserSession? _session;
  String? _errorMessage;

  AuthStatus get status => _status;
  UserSession? get session => _session;
  String? get errorMessage => _errorMessage;

  void _onAuthState(UserSession? session) {
    _session = session;
    _status = session == null
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
    if (session != null) {
      _errorMessage = null;
    }
    notifyListeners();
  }

  Future<void> signIn() async {
    if (_status == AuthStatus.loading) return;
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();

    final result = await signInWithGoogle();
    switch (result) {
      case Ok():
        break;
      case Err(:final failure):
        if (failure.isCancelled) {
          _status = AuthStatus.unauthenticated;
          _errorMessage = null;
        } else {
          _status = AuthStatus.unauthenticated;
          _errorMessage = failure.userMessage;
        }
        notifyListeners();
    }
  }

  /// Limpieza que necesita la sesión todavía abierta (por ejemplo, borrar
  /// el token de avisos de este teléfono). Si falla, se cierra igual.
  Future<void> Function()? beforeSignOut;

  /// Borra la cuenta en la nube y en el teléfono. Lo conecta el contenedor.
  Future<void> Function(String uid)? deleteAccountAction;

  /// Elimina la cuenta y cierra la sesión. Devuelve el error para mostrar,
  /// o null si salió bien.
  Future<String?> deleteAccount() async {
    final uid = _session?.uid;
    final action = deleteAccountAction;
    if (uid == null || action == null) {
      return 'No se pudo eliminar la cuenta. Inténtalo de nuevo.';
    }
    try {
      await action(uid);
    } catch (error) {
      return error.toString();
    }
    await signOut();
    return null;
  }

  Future<void> signOut() async {
    final previous = _status;
    _status = AuthStatus.loading;
    notifyListeners();
    final cleanup = beforeSignOut;
    if (cleanup != null) {
      try {
        await cleanup().timeout(const Duration(seconds: 5));
      } catch (error) {
        debugPrint('Before sign out failed: ${error.runtimeType}');
      }
    }
    final result = await signOutUseCase();
    switch (result) {
      case Ok():
        break;
      case Err(:final failure):
        _status = previous;
        _errorMessage = failure.userMessage;
        notifyListeners();
    }
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
