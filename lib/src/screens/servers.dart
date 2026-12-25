import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../about.dart';
import '../app_state.dart';
import '../store.dart';
import '../ui.dart';
import 'login.dart';

/// The servers on this phone. Tap one to open it; add one with its keyfile (QR code or file).
class ServersScreen extends StatefulWidget {
  const ServersScreen({super.key});
  @override
  State<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends State<ServersScreen> {
  bool _lock = false;
  String? _opening;

  @override
  void initState() {
    super.initState();
    Store.lockEnabled().then((v) => mounted ? setState(() => _lock = v) : null);
  }

  Future<void> _open(SavedServer s) async {
    final app = AppScope.of(context);
    setState(() => _opening = s.kf.key);
    try {
      if (await app.resume(s)) return;
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _opening = null);
    }
    if (mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => LoginScreen(server: s)));
  }

  Future<void> _add(String text) async {
    final app = AppScope.of(context);
    try {
      final s = await app.addKeyfile(text);
      if (!mounted) return;
      toast(context, 'Added ${s.kf.serverName} for ${s.kf.user}');
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => LoginScreen(server: s)));
    } on FormatException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _scan() async {
    final text = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const _ScanScreen()));
    if (text != null) await _add(text);
  }

  Future<void> _file() async {
    final f = await FilePicker.pickFile(dialogTitle: 'The .sfkey file');
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (bytes.length > 8192) {
      if (mounted) toast(context, 'That file is too big to be a keyfile');
      return;
    }
    await _add(utf8.decode(bytes, allowMalformed: true));
  }

  Future<void> _toggleLock(bool on) async {
    if (on) {
      final auth = LocalAuthentication();
      if (!await auth.isDeviceSupported()) {
        if (mounted) toast(context, 'This phone has no screen lock to use');
        return;
      }
      try {
        if (!await auth.authenticate(localizedReason: 'Lock the serverforge app with your fingerprint or screen lock')) return;
      } catch (e) {
        if (mounted) toast(context, 'Could not turn it on: $e');
        return;
      }
    }
    await Store.setLock(on);
    if (mounted) setState(() => _lock = on);
  }

  void _addSheet() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'On the server, the keyfile for this phone is shown with\n'
              'sudo qrencode -t ANSIUTF8 < /etc/serverforge/gateway/keys/USER-DEVICE.sfkey',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('Scan its QR code'),
            onTap: () {
              Navigator.pop(ctx);
              _scan();
            },
          ),
          ListTile(
            leading: const Icon(Icons.file_open_outlined),
            title: const Text('Open the .sfkey file'),
            onTap: () {
              Navigator.pop(ctx);
              _file();
            },
          ),
        ],
      ),
    ),
  );

  Future<void> _confirmRemove(SavedServer s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${s.kf.serverName}?'),
        content: const Text(
          'Its keyfile is deleted from this phone. To use it again you need a new keyfile '
          'from the server (sf-gateway device add). Also revoke this one there: sf-gateway device revoke.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok == true && mounted) await AppScope.of(context).remove(s);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final notice = app.notice;
    if (notice != null) {
      app.notice = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? toast(context, notice) : null);
    }
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your servers'),
        actions: [IconButton(icon: const Icon(Icons.info_outline), tooltip: 'About', onPressed: () => showAbout(context))],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: _addSheet, icon: const Icon(Icons.add), label: const Text('Add server')),
      body: !app.loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                if (app.servers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                    child: Column(
                      children: [
                        Icon(Icons.dns_outlined, size: 56, color: cs.primary),
                        const SizedBox(height: 16),
                        Text('No servers yet', style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 8),
                        const Text(
                          'Signing in takes three things: your username and password, and a keyfile the server '
                          'made for this phone. Add the server with that keyfile.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                for (final s in app.servers)
                  ListTile(
                    leading: CircleAvatar(child: Text(s.kf.serverName.isEmpty ? '?' : s.kf.serverName[0].toUpperCase())),
                    title: Text(s.kf.serverName),
                    subtitle: Text('${s.kf.user} · ${Uri.parse(s.kf.serverUrl).host}'),
                    trailing: _opening == s.kf.key
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                        : PopupMenuButton<String>(
                            onSelected: (_) => _confirmRemove(s),
                            itemBuilder: (_) => [const PopupMenuItem(value: 'remove', child: Text('Remove from this phone'))],
                          ),
                    onTap: _opening == null ? () => _open(s) : null,
                  ),
                if (app.servers.isNotEmpty) const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint),
                  title: const Text('Lock the app'),
                  subtitle: const Text('Fingerprint or screen lock each time it opens'),
                  value: _lock,
                  onChanged: _toggleLock,
                ),
              ],
            ),
    );
  }
}

class _ScanScreen extends StatefulWidget {
  const _ScanScreen();
  @override
  State<_ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<_ScanScreen> {
  bool _done = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan the keyfile')),
    body: Stack(
      children: [
        MobileScanner(
          onDetect: (c) {
            final v = c.barcodes.isEmpty ? null : c.barcodes.first.rawValue;
            if (_done || v == null || !v.contains('serverforge_keyfile')) return;
            _done = true;
            Navigator.pop(context, v);
          },
        ),
        const Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Card(
              child: Padding(padding: EdgeInsets.all(12), child: Text('Point the camera at the QR code the server printed')),
            ),
          ),
        ),
      ],
    ),
  );
}
