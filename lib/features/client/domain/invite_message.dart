/// Mensaje para invitar al cliente a ver su cuenta en Don Dale.
///
/// El enlace de Play Store lleva el código: al instalar, la app lo lee y lo
/// vincula sola. El código va también escrito, por si hay que teclearlo
/// (instaló de otra forma o ya tenía la app).
final class InviteMessage {
  const InviteMessage._();

  static const packageName = 'com.daleu.dale_u';

  static String playStoreUrl(String code) {
    return Uri.https('play.google.com', '/store/apps/details', {
      'id': packageName,
      'referrer': 'codigo=$code',
    }).toString();
  }

  static String text({
    required String clientName,
    required String vendorName,
    required String code,
  }) {
    final firstName = clientName.trim().split(RegExp(r'\s+')).first;
    final from = vendorName.trim().isEmpty ? 'tu panadero' : vendorName.trim();
    return 'Hola $firstName, te saluda $from. '
        'Ahora puedes ver tu cuenta conmigo en la app Don Dale: '
        '${playStoreUrl(code)}\n\n'
        'Instálala y entra con tu cuenta de Google. '
        'Si te pide un código, escribe: $code';
  }
}
