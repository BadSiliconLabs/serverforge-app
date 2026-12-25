import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../about.dart';
import '../app_state.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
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
    final ok = await confirm(
      context,
      'Remove ${s.kf.serverName}?',
      'Its keyfile is deleted from this phone. To use it again you need a new keyfile '
          'from the server (sf-gateway device add). Also revoke this one there: sf-gateway device revoke.',
      'Remove',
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
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        actions: [IconButton(icon: const Icon(Icons.info_outline_rounded), tooltip: 'About', onPressed: () => showAbout(context))],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: _addSheet, icon: const Icon(Icons.add_rounded), label: const Text('Add server')),
      body: !app.loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
              children: [
                const Align(alignment: Alignment.centerLeft, child: AnvilMark(width: 84)),
                const SizedBox(height: 14),
                Text('serverforge', style: Forge.head(34, weight: FontWeight.w700, spacing: -1)),
                const SizedBox(height: 4),
                Text(app.servers.isEmpty ? 'Your home server, in your pocket.' : 'Your servers', style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(height: 28),
                if (app.servers.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Bubble(Icons.key_rounded, Forge.ember, size: 48),
                          const SizedBox(height: 14),
                          Text('No servers yet', style: t.titleLarge),
                          const SizedBox(height: 6),
                          Text(
                            'Signing in takes three things: your username and password, and a keyfile the server '
                            'made for this phone. Add the server with that keyfile.',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                for (final s in app.servers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(20),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _opening == null ? () => _open(s) : null,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
                          child: Row(
                            children: [
                              Container(
                                width: 50,
                                height: 50,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  gradient: Forge.glow,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [BoxShadow(color: Forge.ember.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 4))],
                                ),
                                child: Text(
                                  s.kf.serverName.isEmpty ? '?' : s.kf.serverName[0].toUpperCase(),
                                  style: Forge.head(22, weight: FontWeight.w700, color: const Color(0xFF1A0E05)),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s.kf.serverName, style: t.titleMedium),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${s.kf.user} · ${Uri.parse(s.kf.serverUrl).host}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              _opening == s.kf.key
                                  ? const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
                                    )
                                  : PopupMenuButton<String>(
                                      onSelected: (_) => _confirmRemove(s),
                                      itemBuilder: (_) => [const PopupMenuItem(value: 'remove', child: Text('Remove from this phone'))],
                                    ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile(
                    secondary: const Icon(Icons.fingerprint_rounded),
                    title: const Text('Lock the app'),
                    subtitle: const Text('Fingerprint or screen lock each time it opens'),
                    value: _lock,
                    onChanged: _toggleLock,
                  ),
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
