import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'keyfile.dart';
import 'store.dart';

/// The servers on this phone and the one that is open.
class AppState extends ChangeNotifier {
  List<SavedServer> servers = [];
  SavedServer? current;
  Gateway? gw;
  bool loaded = false;

  /// A message for the server list (a session that ended on its own), shown once.
  String? notice;

  /// Text another app shared, waiting until a server is open.
  String? shared;
  void share(String text) {
    shared = text;
    notifyListeners();
  }

  Future<void> load() async {
    servers = await Store.load();
    loaded = true;
    notifyListeners();
  }

  Future<void> _persist() => Store.save(servers);

  /// A keyfile from a QR code or a file. Same server and user: it replaces the old one.
  Future<SavedServer> addKeyfile(String text) async {
    final kf = Keyfile.parse(text);
    servers.removeWhere((s) => s.kf.key == kf.key);
    final s = SavedServer(kf);
    servers.add(s);
    await _persist();
    notifyListeners();
    return s;
  }

  Future<void> remove(SavedServer s) async {
    if (current == s) await signOut();
    servers.remove(s);
    await _persist();
    notifyListeners();
  }

  Gateway gatewayFor(SavedServer s) => Gateway(
    s.kf,
    caPem: s.caPem,
    refresh: s.refresh,
    onRefresh: (r) {
      s.refresh = r;
      _persist();
    },
    onSignedOut: () {
      s.refresh = null;
      _persist();
      if (current == s) {
        notice = 'Signed out of ${s.kf.serverName}: sign in again';
        current = null;
        gw = null;
        notifyListeners();
      }
    },
  );

  /// Opens a server: with the stored refresh token (and this device's signature) when there is one.
  Future<bool> resume(SavedServer s) async {
    if (s.refresh == null) return false;
    final g = gatewayFor(s);
    try {
      if (!await g.resume()) return false;
    } on ApiError catch (e) {
      if (e.code == 401) return false;
      rethrow;
    }
    await _open(s, g);
    return true;
  }

  Future<void> signIn(SavedServer s, String password) async {
    final g = gatewayFor(s);
    await g.login(password);
    await _open(s, g);
  }

  Future<void> _open(SavedServer s, Gateway g) async {
    s.caPem = g.caPem;
    s.refresh = g.refresh;
    await _persist();
    current = s;
    gw = g;
    notifyListeners();
  }

  Future<void> signOut() async {
    final s = current;
    await gw?.logout();
    if (s != null) {
      s.refresh = null;
      await _persist();
    }
    current = null;
    gw = null;
    notifyListeners();
  }

  void close() {
    current = null;
    gw = null;
    notifyListeners();
  }
}

/// Makes the state reachable from every screen.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);
  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
