// Against a real server: SF_LIVE_KEYFILE (a .sfkey), SF_LIVE_PASSWORD_FILE (the password, in a file),
// optional SF_LIVE_PROXY (host:port of an HTTP CONNECT proxy that reaches the server). Skipped otherwise.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:serverforge_app/src/api.dart';
import 'package:serverforge_app/src/keyfile.dart';

/// Every HttpClient (the pinned ones too) goes through SF_LIVE_PROXY.
class _ViaProxy extends HttpOverrides {
  final String proxy;
  _ViaProxy(this.proxy);
  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context)..findProxy = (_) => 'PROXY $proxy';
}

void main() {
  final env = Platform.environment;
  final kfPath = env['SF_LIVE_KEYFILE'], pwPath = env['SF_LIVE_PASSWORD_FILE'];
  final skip = kfPath == null || pwPath == null ? 'set SF_LIVE_KEYFILE and SF_LIVE_PASSWORD_FILE' : null;

  test(
    'sign in, pinned, then the API',
    () async {
      if (env['SF_LIVE_PROXY'] != null) HttpOverrides.global = _ViaProxy(env['SF_LIVE_PROXY']!);
      final kf = Keyfile.parse(File(kfPath!).readAsStringSync());
      final gw = Gateway(kf);
      await expectLater(gw.login('wrong password'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 401)));
      await gw.login(File(pwPath!).readAsStringSync().trim());
      expect(gw.caPem, kf.caSha256 == null ? isNull : isNotNull);
      expect(gw.isAdmin, isTrue);
      final me = await gw.get('/api/v1/me') as Map;
      expect(me['user'], kf.user);
      final st = await gw.get('/api/v1/status') as Map;
      expect(st['live'], isNotNull);
      expect(await gw.get('/api/v1/services'), isNotEmpty);
      expect(await gw.get('/api/v1/media/titles'), isA<List>());
      final sso = await gw.post('/api/v1/sessions/authelia') as Map;
      expect((sso['cookie'] as Map)['name'], 'authelia_session');
      final host = Uri.parse((await gw.get('/api/v1/services') as List).first['url'] as String).host;
      expect(await gw.leafCertificate(host), isNotNull, reason: 'the web views compare against this');
      // a new access token needs the refresh token AND this device's signature
      final oldRefresh = gw.refresh;
      expect(await gw.resume(), isTrue);
      expect(gw.refresh, isNot(oldRefresh));
      await gw.logout();
      // a wrong pin: refused before any password is sent
      final bad = Gateway(Keyfile.parse(File(kfPath).readAsStringSync().replaceFirst(kf.caSha256 ?? 'x', '0' * 64)));
      if (kf.caSha256 != null) await expectLater(bad.login('x'), throwsA(isA<ApiError>()));
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
