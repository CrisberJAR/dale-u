import 'package:dale_u/features/client/domain/invite_code.dart';
import 'package:flutter/foundation.dart';
import 'package:play_install_referrer/play_install_referrer.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Código que vino en el enlace de invitación de Play Store.
///
/// Se entrega una sola vez por instalación: si el cliente luego se
/// desvincula o el código falla, no se vuelve a intentar solo.
final class InstallInvite {
  const InstallInvite._();

  static const _usedKey = 'install_invite.used';

  static Future<String?> take() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (preferences.getBool(_usedKey) ?? false) return null;
      final details = await PlayInstallReferrer.installReferrer.timeout(
        const Duration(seconds: 5),
      );
      await preferences.setBool(_usedKey, true);
      return InviteCode.fromReferrer(details.installReferrer);
    } catch (error) {
      // Sin Play Store (APK suelto) o sin respuesta: queda el código a mano.
      debugPrint('Install referrer unavailable: ${error.runtimeType}');
      return null;
    }
  }
}
