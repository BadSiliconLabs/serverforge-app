import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';

import 'keyfile.dart';

class ApiError implements Exception {
  final int code;
  final String message;
  ApiError(this.code, this.message);
  @override
  String toString() => message;
}

/// Talks to one server's gateway. HTTPS only; when the keyfile names a certificate authority
/// (a server at home, with Caddy's local authority), that authority and nothing else is trusted.
class Gateway {
  final Keyfile kf;
  String? caPem; // the pinned root, once checked against kf.caSha256
  String? access, refresh, role;
  DateTime accessUntil = DateTime.fromMillisecondsSinceEpoch(0);
  final void Function()? onSignedOut;
  final void Function(String refresh)? onRefresh;
  HttpClient? _client;

  /// Tests only: send every connection through this HTTP proxy ("host:port").
  static String? testProxy;
  static void _proxy(HttpClient c) {
    if (testProxy != null) c.findProxy = (_) => 'PROXY $testProxy';
  }

  Gateway(this.kf, {this.caPem, this.refresh, this.onSignedOut, this.onRefresh});

  bool get isAdmin => role == 'admin';

  // ---- TLS: the pinned authority
  static List<int> pemToDer(String pem) {
    final body = pem.replaceAll(RegExp(r'-----[A-Z ]+-----'), '').replaceAll(RegExp(r'\s'), '');
    return base64.decode(body);
  }

  static Future<String> sha256Hex(List<int> data) async {
    final h = await Sha256().hash(data);
    return h.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Fetches the server's root certificate (no trust needed: its fingerprint is checked against the keyfile).
  Future<void> pin() async {
    final want = kf.caSha256;
    if (want == null) return;
    if (caPem != null && await sha256Hex(pemToDer(caPem!)) == want) return;
    final c = HttpClient()..badCertificateCallback = (_, _, _) => true; // only for this one download
    _proxy(c);
    try {
      final req = await c.getUrl(Uri.parse('${kf.serverUrl}/api/v1/ca')).timeout(const Duration(seconds: 15));
      final res = await req.close().timeout(const Duration(seconds: 15));
      final body = await res.transform(utf8.decoder).join();
      final pem = (jsonDecode(body) as Map)['pem'] as String? ?? '';
      if (pem.isEmpty || await sha256Hex(pemToDer(pem)) != want) {
        throw ApiError(0, 'The server did not show the certificate authority this keyfile trusts. Someone may be in between: do not sign in on this network.');
      }
      caPem = pem;
      _client = null;
    } on SocketException catch (e) {
      throw ApiError(0, 'Cannot reach ${Uri.parse(kf.serverUrl).host}: ${e.osError?.message ?? e.message}');
    } on TimeoutException {
      throw ApiError(0, 'Cannot reach ${Uri.parse(kf.serverUrl).host} (no answer)');
    } on HttpException catch (e) {
      throw ApiError(0, 'Cannot reach ${Uri.parse(kf.serverUrl).host}: ${e.message}');
    } on FormatException {
      throw ApiError(0, 'The server at ${Uri.parse(kf.serverUrl).host} is not a serverforge gateway');
    } finally {
      c.close();
    }
  }

  HttpClient get client {
    if (_client != null) return _client!;
    if (kf.caSha256 != null && caPem != null) {
      final ctx = SecurityContext(withTrustedRoots: false)..setTrustedCertificatesBytes(utf8.encode(caPem!));
      _client = HttpClient(context: ctx);
    } else {
      _client = HttpClient();
    }
    _client!.connectionTimeout = const Duration(seconds: 15);
    _proxy(_client!);
    return _client!;
  }

  /// The certificate a host shows over the pinned connection (the web views compare against it).
  Future<List<int>?> leafCertificate(String host) async {
    try {
      final req = await client.getUrl(Uri.https(host, '/'));
      req.followRedirects = false;
      final res = await req.close();
      await res.drain<void>();
      return res.certificate?.der;
    } catch (_) {
      return null;
    }
  }

  // ---- requests
  Future<dynamic> _raw(String method, String path, {Object? body, bool auth = true}) async {
    await pin();
    final HttpClientRequest req;
    try {
      req = await client.openUrl(method, Uri.parse('${kf.serverUrl}$path'));
    } on SocketException catch (e) {
      throw ApiError(0, 'Cannot reach ${Uri.parse(kf.serverUrl).host}: ${e.osError?.message ?? e.message}');
    } on HandshakeException {
      throw ApiError(0, 'The server\'s certificate is not the one this keyfile trusts.');
    } on HttpException catch (e) {
      throw ApiError(0, 'Cannot reach ${Uri.parse(kf.serverUrl).host}: ${e.message}');
    }
    req.headers.set('Accept', 'application/json');
    if (auth && access != null) req.headers.set('Authorization', 'Bearer $access');
    if (body != null) {
      final bytes = utf8.encode(jsonEncode(body));
      req.headers.contentType = ContentType.json;
      req.contentLength = bytes.length; // not chunked: the gateway reads Content-Length
      req.add(bytes);
    }
    final res = await req.close().timeout(const Duration(seconds: 120));
    final text = await res.transform(utf8.decoder).join();
    dynamic data;
    try {
      data = text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      data = null;
    }
    if (res.statusCode >= 400) {
      final msg = data is Map && data['error'] is String ? data['error'] as String : 'The server answered ${res.statusCode}';
      throw ApiError(res.statusCode, msg);
    }
    return data;
  }

  /// The signature the gateway checks: Ed25519 over "serverforge-login\n{server_id}\n{user}\n{device_id}\n{challenge}".
  static Future<String> signLogin(String privateKey, String serverId, String user, String deviceId, String challenge) async {
    final algo = Ed25519();
    final pair = await algo.newKeyPairFromSeed(unb64(privateKey));
    final sig = await algo.sign(utf8.encode('serverforge-login\n$serverId\n$user\n$deviceId\n$challenge'), keyPair: pair);
    return b64(sig.bytes);
  }

  Future<String> _sign(String challenge, String serverId) => signLogin(kf.privateKey, serverId, kf.user, kf.deviceId, challenge);

  Future<Map> _signed(String what, Map<String, Object?> extra) async {
    final ch = await _raw('POST', '/api/v1/auth/challenge', body: {'user': kf.user, 'device_id': kf.deviceId}, auth: false) as Map;
    if (ch['server_id'] != kf.serverId) {
      throw ApiError(0, 'This is a different server than the one the keyfile was made on.');
    }
    final sig = await _sign(ch['challenge'] as String, ch['server_id'] as String);
    final r = await _raw('POST', '/api/v1/auth/$what',
        body: {'user': kf.user, 'device_id': kf.deviceId, 'challenge': ch['challenge'], 'signature': sig, ...extra}, auth: false) as Map;
    access = r['access'] as String;
    refresh = r['refresh'] as String;
    role = r['role'] as String?;
    accessUntil = DateTime.now().add(Duration(seconds: (r['expires_in'] as num? ?? 900).toInt() - 30));
    onRefresh?.call(refresh!);
    return r;
  }

  /// Username (from the keyfile) + password + the keyfile's signature.
  Future<void> login(String password) => _signed('login', {'password': password});

  /// A new access token: the refresh token AND a fresh signature from this device.
  Future<bool> resume() async {
    if (refresh == null) return false;
    try {
      await _signed('refresh', {'refresh': refresh});
      return true;
    } on ApiError catch (e) {
      if (e.code == 401) {
        refresh = null;
        access = null;
      }
      rethrow;
    }
  }

  Future<dynamic> call(String method, String path, [Object? body]) async {
    if (access == null || DateTime.now().isAfter(accessUntil)) {
      if (!await _tryResume()) throw ApiError(401, 'Sign in again');
    }
    try {
      return await _raw(method, path, body: body);
    } on ApiError catch (e) {
      if (e.code != 401) rethrow;
      if (!await _tryResume()) throw ApiError(401, 'Sign in again');
      return _raw(method, path, body: body);
    }
  }

  Future<bool> _tryResume() async {
    try {
      return await resume();
    } on ApiError catch (e) {
      if (e.code == 401) {
        onSignedOut?.call();
        return false;
      }
      rethrow;
    }
  }

  Future<dynamic> get(String path) => call('GET', path);
  Future<dynamic> post(String path, [Object? body]) => call('POST', path, body ?? {});

  Future<void> logout() async {
    try {
      await _raw('POST', '/api/v1/auth/logout', body: {'access': access, 'refresh': refresh}, auth: false);
    } catch (_) {}
    access = refresh = null;
  }
}
