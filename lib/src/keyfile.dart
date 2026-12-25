import 'dart:convert';

/// The .sfkey file the server makes for one device (`sf-gateway device add USER DEVICE`).
/// It is half of a sign-in: the password is the other half, so it is kept in secure storage.
class Keyfile {
  final String serverUrl, serverId, serverName, user, device, deviceId, privateKey;
  final String? caSha256;
  Keyfile({
    required this.serverUrl,
    required this.serverId,
    required this.serverName,
    required this.user,
    required this.device,
    required this.deviceId,
    required this.privateKey,
    this.caSha256,
  });

  static Keyfile parse(String text) {
    final Object? j;
    try {
      j = jsonDecode(text.trim());
    } on FormatException {
      throw const FormatException('This is not a serverforge keyfile');
    }
    if (j is! Map || j['serverforge_keyfile'] != 1) throw const FormatException('This is not a serverforge keyfile');
    final Map m = j;
    String need(String k) {
      final v = m[k];
      if (v is! String || v.isEmpty) throw FormatException('The keyfile has no $k');
      return v;
    }

    final url = need('server_url');
    final u = Uri.tryParse(url);
    if (u == null || u.scheme != 'https' || u.host.isEmpty) {
      throw const FormatException('The keyfile has no https:// address for the server (set GATEWAY_DOMAIN or GATEWAY_URL, then make a new keyfile)');
    }
    final ca = m['ca_sha256'];
    return Keyfile(
      serverUrl: url.replaceAll(RegExp(r'/+$'), ''),
      serverId: need('server_id'),
      serverName: (m['server_name'] as String?) ?? u.host,
      user: need('user'),
      device: need('device'),
      deviceId: need('device_id'),
      privateKey: need('private_key'),
      caSha256: ca is String && RegExp(r'^[0-9a-f]{64}$').hasMatch(ca) ? ca : null,
    );
  }

  Map<String, Object?> toJson() => {
    'serverforge_keyfile': 1,
    'server_url': serverUrl,
    'server_id': serverId,
    'server_name': serverName,
    'ca_sha256': caSha256,
    'user': user,
    'device': device,
    'device_id': deviceId,
    'private_key': privateKey,
  };

  /// One entry per server and user (a keyfile for the same pair replaces the old one).
  String get key => '$serverId/$user';
}

List<int> unb64(String s) => base64Url.decode(s + '=' * ((4 - s.length % 4) % 4));
String b64(List<int> b) => base64Url.encode(b).replaceAll('=', '');
