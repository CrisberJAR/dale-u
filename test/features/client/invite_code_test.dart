import 'package:dale_u/features/client/domain/invite_message.dart';
import 'package:dale_u/features/client/domain/invite_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('genera 6 caracteres del alfabeto seguro', () {
    final code = InviteCode.generate();
    expect(code.length, 6);
    expect(InviteCode.parse(code), code);
  });

  test('acepta minúsculas y recorta espacios', () {
    expect(InviteCode.parse(' ab-c23x '), isNotNull);
    expect(InviteCode.parse('hola'), isNull);
    expect(InviteCode.parse('000000'), isNull);
  });

  group('fromReferrer (invitación de Play Store)', () {
    test('lee el código del referrer', () {
      expect(InviteCode.fromReferrer('codigo=K7MP2Q'), 'K7MP2Q');
      expect(InviteCode.fromReferrer('utm_source=x&codigo=k7mp2q'), 'K7MP2Q');
    });

    test('sin código o con basura no inventa nada', () {
      expect(InviteCode.fromReferrer(null), isNull);
      expect(InviteCode.fromReferrer(''), isNull);
      expect(
        InviteCode.fromReferrer('utm_source=google-play&utm_medium=organic'),
        isNull,
      );
      expect(InviteCode.fromReferrer('codigo=ABC'), isNull);
      expect(InviteCode.fromReferrer('codigo=%ZZ'), isNull);
    });

    test('el enlace del mensaje lleva el código que se puede leer', () {
      final url = Uri.parse(InviteMessage.playStoreUrl('K7MP2Q'));
      expect(url.queryParameters['id'], 'com.daleu.dale_u');
      expect(
        InviteCode.fromReferrer(url.queryParameters['referrer']),
        'K7MP2Q',
      );
    });

    test('el mensaje trae el código escrito como respaldo', () {
      final text = InviteMessage.text(
        clientName: 'María López',
        vendorName: 'Don Pan',
        code: 'K7MP2Q',
      );
      expect(text, contains('Hola María'));
      expect(text, contains('escribe: K7MP2Q'));
      expect(text, contains('play.google.com'));
    });
  });
}
