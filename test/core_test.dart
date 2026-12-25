import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:serverforge_app/src/api.dart';
import 'package:serverforge_app/src/keyfile.dart';

void main() {
  test('signatures match the gateway (Python cryptography, same seed)', () async {
    final sig = await Gateway.signLogin('AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8', 'SID', 'admin', 'DEV-1', 'CHALLENGE');
    expect(sig, 'fEQdjUD38RIDyH1RHLRjX9Z3H_TJ2I-awaD_UqTpjLNZR9nvTfK452vwZQaeoX-17rRqoV2DnASrsr3QVZ_pDg');
  });

  test('the pinned CA fingerprint is SHA-256 of the DER root (as the server writes it)', () async {
    final pem = File('test/root.crt').readAsStringSync();
    expect(await Gateway.sha256Hex(Gateway.pemToDer(pem)), '4cfb986f8755941919398f1ac881ce655689e7fa69016799303ace6f18b8fdeb');
  });

  group('keyfile', () {
    const good =
        '{"serverforge_keyfile": 1, "server_url": "https://gateway.home.lan/", "server_id": "S", "server_name": "forge01",'
        ' "ca_sha256": "4cfb986f8755941919398f1ac881ce655689e7fa69016799303ace6f18b8fdeb", "user": "admin", "device": "phone",'
        ' "device_id": "D", "private_key": "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8"}';
    test('parses, trims the address', () {
      final k = Keyfile.parse(good);
      expect(k.serverUrl, 'https://gateway.home.lan');
      expect(k.caSha256, isNotNull);
      expect(k.key, 'S/admin');
    });
    test('refuses plain http, garbage and missing keys', () {
      expect(() => Keyfile.parse(good.replaceFirst('https://', 'http://')), throwsFormatException);
      expect(() => Keyfile.parse('hello'), throwsFormatException);
      expect(() => Keyfile.parse(good.replaceFirst('"private_key"', '"x"')), throwsFormatException);
    });
    test('a malformed fingerprint means no pin, not a broken one', () {
      expect(Keyfile.parse(good.replaceFirst('4cfb98', 'zz')).caSha256, isNull);
    });
  });
}
