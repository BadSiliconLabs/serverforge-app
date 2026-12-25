import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';

/// This phone's SSH key for one server: made on the phone, kept in its secure storage, never sent
/// anywhere but its public half (which the gateway accepts only for connections through itself).
class DeviceSshKey {
  final Uint8List seed, publicKey;
  DeviceSshKey(this.seed, this.publicKey);

  static const _s = FlutterSecureStorage();

  static Future<DeviceSshKey> forServer(Gateway gw) async {
    final name = 'ssh.${gw.kf.serverId}.${gw.kf.deviceId}';
    final algo = Ed25519();
    final saved = await _s.read(key: name);
    final seed = saved != null ? base64.decode(saved) : await (await algo.newKeyPair()).extractPrivateKeyBytes();
    final pair = await algo.newKeyPairFromSeed(seed);
    final pub = (await pair.extractPublicKey()).bytes;
    if (saved == null) await _s.write(key: name, value: base64.encode(seed));
    return DeviceSshKey(Uint8List.fromList(seed), Uint8List.fromList(pub));
  }

  /// "ssh-ed25519 AAAA..." as authorized_keys wants it
  String get openSsh {
    Uint8List str(List<int> b) => Uint8List.fromList([...(ByteData(4)..setUint32(0, b.length)).buffer.asUint8List(), ...b]);
    return 'ssh-ed25519 ${base64.encode([...str(utf8.encode('ssh-ed25519')), ...str(publicKey)])}';
  }

  OpenSSHEd25519KeyPair pair(String comment) => OpenSSHEd25519KeyPair(publicKey, Uint8List.fromList([...seed, ...publicKey]), comment);
}

/// An SSH connection carried by the gateway's WebSocket (/api/v1/ssh/connect).
class GatewaySshSocket implements SSHSocket {
  final WebSocket _ws;
  final _in = StreamController<Uint8List>();
  final _done = Completer<void>();
  late final _out = _WsSink(_ws);

  GatewaySshSocket._(this._ws) {
    _ws.listen(
      (d) => _in.add(d is String ? Uint8List.fromList(utf8.encode(d)) : Uint8List.fromList(d as List<int>)),
      onError: (Object e) {
        _in.addError(e);
        if (!_done.isCompleted) _done.complete();
      },
      onDone: () {
        _in.close();
        if (!_done.isCompleted) _done.complete();
      },
      cancelOnError: true,
    );
  }

  static Future<GatewaySshSocket> open(Gateway gw) async {
    final url = Uri.parse(gw.kf.serverUrl).replace(scheme: 'wss', path: '/api/v1/ssh/connect');
    try {
      final ws = await WebSocket.connect(
        url.toString(),
        headers: {'Authorization': 'Bearer ${gw.access}'},
        customClient: gw.client,
      ).timeout(const Duration(seconds: 20));
      ws.pingInterval = const Duration(seconds: 25);
      return GatewaySshSocket._(ws);
    } on WebSocketException catch (e) {
      throw ApiError(0, 'The server did not open the SSH connection: ${e.message}');
    } on SocketException catch (e) {
      throw ApiError(0, 'Cannot reach ${url.host}: ${e.osError?.message ?? e.message}');
    } on TimeoutException {
      throw ApiError(0, 'Cannot reach ${url.host} (no answer)');
    }
  }

  @override
  Stream<Uint8List> get stream => _in.stream;
  @override
  StreamSink<List<int>> get sink => _out;
  @override
  Future<void> get done => _done.future;
  @override
  Future<void> close() async {
    await _ws.close();
    return done;
  }

  @override
  void destroy() => _ws.close();
  @override
  Future<void> flush() async {}
}

class _WsSink implements StreamSink<List<int>> {
  final WebSocket ws;
  _WsSink(this.ws);
  @override
  void add(List<int> data) => ws.add(data is Uint8List ? data : Uint8List.fromList(data));
  @override
  void addError(Object error, [StackTrace? stackTrace]) => ws.addError(error, stackTrace);
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach(add);
  @override
  Future<void> close() => ws.close();
  @override
  Future<void> get done => ws.done;
}
