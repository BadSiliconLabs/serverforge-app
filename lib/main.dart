import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'src/app_state.dart';
import 'src/screens/home.dart';
import 'src/screens/servers.dart';
import 'src/store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ServerforgeApp(state: AppState()..load()));
}

class ServerforgeApp extends StatelessWidget {
  final AppState state;
  const ServerforgeApp({super.key, required this.state});

  ThemeData _theme(Brightness b) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE8833A), brightness: b),
    useMaterial3: true,
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
  );

  @override
  Widget build(BuildContext context) => AppScope(
    state: state,
    child: MaterialApp(
      title: 'serverforge',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: const _Gate(),
    ),
  );
}

/// The optional lock (fingerprint or screen lock), then the open server or the server list.
class _Gate extends StatefulWidget {
  const _Gate();
  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> with WidgetsBindingObserver {
  bool? _unlocked;
  DateTime? _away;

  static const _share = MethodChannel('serverforge/share');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _unlock();
    _share.setMethodCallHandler((call) async {
      if (call.method == 'shared') await _takeShared();
    });
    _takeShared();
  }

  Future<void> _takeShared() async {
    try {
      final text = await _share.invokeMethod<String>('take');
      if (text != null && text.trim().isNotEmpty && mounted) AppScope.of(context).share(text);
    } on PlatformException {
      // not on Android
    } on MissingPluginException {
      // not on Android
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) _away = DateTime.now();
    // back after more than a minute: lock again
    if (s == AppLifecycleState.resumed && _away != null && DateTime.now().difference(_away!) > const Duration(minutes: 1)) _unlock();
  }

  Future<void> _unlock() async {
    if (!await Store.lockEnabled()) {
      if (mounted) setState(() => _unlocked = true);
      return;
    }
    if (mounted) setState(() => _unlocked = false);
    try {
      final ok = await LocalAuthentication().authenticate(localizedReason: 'Unlock serverforge');
      if (mounted) setState(() => _unlocked = ok);
    } on PlatformException {
      if (mounted) setState(() => _unlocked = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked != true) {
      return Scaffold(
        body: Center(
          child: _unlocked == null
              ? const CircularProgressIndicator()
              : FilledButton.icon(onPressed: _unlock, icon: const Icon(Icons.fingerprint), label: const Text('Unlock')),
        ),
      );
    }
    final app = AppScope.of(context);
    return app.gw != null ? const HomeScreen() : const ServersScreen();
  }
}
