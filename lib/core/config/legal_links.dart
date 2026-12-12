import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Páginas que Google Play exige enlazar desde la app.
final class LegalLinks {
  const LegalLinks._();

  static final privacy = Uri.parse(
    'https://don-dale-5b361.web.app/privacidad.html',
  );

  static Future<void> openPrivacy(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    var opened = false;
    try {
      opened = await launchUrl(privacy, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      messenger?.showSnackBar(
        SnackBar(content: Text('Abre en el navegador: $privacy')),
      );
    }
  }
}
