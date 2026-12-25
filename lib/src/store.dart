import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'keyfile.dart';

/// One server this phone can sign in to: its keyfile (half of the sign-in), the pinned authority and,
/// while signed in, the refresh token (it only works together with this device's key).
class SavedServer {
  Keyfile kf;
  String? caPem, refresh;
  SavedServer(this.kf, {this.caPem, this.refresh});

  Map<String, Object?> toJson() => {'keyfile': kf.toJson(), 'ca_pem': caPem, 'refresh': refresh};
  static SavedServer fromJson(Map j) =>
      SavedServer(Keyfile.parse(jsonEncode(j['keyfile'])), caPem: j['ca_pem'] as String?, refresh: j['refresh'] as String?);
}

/// Everything lives in the Android keystore-backed storage, never in plain files.
class Store {
  static const _s = FlutterSecureStorage();
  static const _key = 'servers.v1';

  static Future<List<SavedServer>> load() async {
    final raw = await _s.read(key: _key);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map((e) => SavedServer.fromJson(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<SavedServer> servers) =>
      _s.write(key: _key, value: jsonEncode(servers.map((e) => e.toJson()).toList()));

  static Future<bool> lockEnabled() async => (await _s.read(key: 'lock')) == 'yes';
  static Future<void> setLock(bool on) => _s.write(key: 'lock', value: on ? 'yes' : 'no');
}
