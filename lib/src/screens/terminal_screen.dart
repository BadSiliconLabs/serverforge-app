import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import '../api.dart';
import '../ssh.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

/// A shell on the server, as its admin account. The app is the SSH client; the gateway only carries
/// the connection to sshd, which checks this phone's key (and a 2FA code, when SSH asks for one).
class TerminalScreen extends StatefulWidget {
  final Gateway gw;
  const TerminalScreen({super.key, required this.gw});
  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  final _term = Terminal(maxLines: 5000);
  final _focus = FocusNode();
  Map? _info;
  String? _error, _step;
  bool _needsKey = false, _ctrl = false, _connected = false;
  SSHClient? _client;
  SSHSession? _session;
  StreamSubscription? _out;

  @override
  void initState() {
    super.initState();
    _term.onOutput = (data) {
      if (_ctrl && data.length == 1) {
        final c = data.toUpperCase().codeUnitAt(0);
        if (c >= 64 && c < 96) data = String.fromCharCode(c - 64);
        setState(() => _ctrl = false);
      }
      _session?.write(Uint8List.fromList(utf8.encode(data)));
    };
    _term.onResize = (w, h, _, _) => _session?.resizeTerminal(w, h);
    _start();
  }

  @override
  void dispose() {
    _out?.cancel();
    _session?.close();
    _client?.close();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _error = null;
      _needsKey = false;
      _step = 'Asking the server…';
    });
    try {
      _info = await widget.gw.get('/api/v1/ssh') as Map;
      if (_info!['key_authorized'] != true) {
        setState(() {
          _needsKey = true;
          _step = null;
        });
        return;
      }
      await _connect();
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  Future<void> _allow() async {
    final pw = await _askPassword();
    if (pw == null) return;
    setState(() => _step = 'Adding this phone\'s key…');
    try {
      final key = await DeviceSshKey.forServer(widget.gw);
      await widget.gw.post('/api/v1/ssh/key', {'public_key': key.openSsh, 'password': pw});
      await _start();
    } catch (e) {
      if (mounted) {
        setState(() => _step = null);
        toast(context, errText(e));
      }
    }
  }

  Future<void> _connect() async {
    setState(() => _step = 'Connecting…');
    final key = await DeviceSshKey.forServer(widget.gw);
    await widget.gw.get('/api/v1/ssh'); // a fresh token for the WebSocket
    final socket = await GatewaySshSocket.open(widget.gw);
    final known = ((_info!['host_keys'] as List?) ?? []).map((k) => '${(k as Map)['sha256']}').toSet();
    final client = SSHClient(
      socket,
      username: '${_info!['user']}',
      identities: [key.pair('serverforge-app')],
      // the server's own key, as the gateway (over the pinned connection) reported it
      onVerifyHostKey: (type, fp) => known.contains(utf8.decode(fp)),
      onUserInfoRequest: _answerPrompts,
    );
    _client = client;
    try {
      final session = await client.shell(
        pty: SSHPtyConfig(type: 'xterm-256color', width: _term.viewWidth, height: _term.viewHeight),
      );
      _session = session;
      _out = session.stdout.cast<List<int>>().transform(const Utf8Decoder(allowMalformed: true)).listen(_term.write);
      session.stderr.cast<List<int>>().transform(const Utf8Decoder(allowMalformed: true)).listen(_term.write);
      session.done.then((_) {
        if (mounted) setState(() => _connected = false);
        _term.write('\r\n[the session ended]\r\n');
      });
      if (mounted) {
        setState(() {
          _connected = true;
          _step = null;
        });
        _focus.requestFocus();
      }
    } on SSHHostkeyError {
      throw ApiError(0, 'The server\'s SSH key is not the one the gateway reported. Not connecting.');
    } on SSHAuthFailError {
      throw ApiError(0, 'SSH did not accept this phone\'s key. If it was removed on the server, add it again.');
    }
  }

  Future<List<String>?> _answerPrompts(SSHUserInfoRequest r) async {
    final ctrls = [for (final _ in r.prompts) TextEditingController()];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(r.name.isEmpty ? 'SSH asks' : r.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (r.instruction.isNotEmpty) Text(r.instruction),
            for (var i = 0; i < r.prompts.length; i++)
              TextField(
                controller: ctrls[i],
                autofocus: i == 0,
                obscureText: !r.prompts[i].echo,
                decoration: InputDecoration(labelText: r.prompts[i].promptText.trim()),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
        ],
      ),
    );
    return ok == true ? [for (final c in ctrls) c.text] : null;
  }

  Future<String?> _askPassword() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Allow SSH from this phone?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'This phone gets its own SSH key for ${_info?['user']} on the server. It works only through the app, '
              'and goes when the phone is revoked. Your password, to confirm:',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              autofocus: true,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password'),
              onSubmitted: (_) => Navigator.pop(ctx, true),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Allow')),
        ],
      ),
    );
    return ok == true && c.text.isNotEmpty ? c.text : null;
  }

  Future<void> _removeKey() async {
    final ok = await confirm(context, 'Remove this phone\'s SSH key?', 'SSH from the app stops working on this phone until you allow it again.', 'Remove');
    if (ok != true) return;
    try {
      await widget.gw.post('/api/v1/ssh/key/remove', {});
      _session?.close();
      _client?.close();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  void _send(String s) {
    _session?.write(Uint8List.fromList(utf8.encode(s)));
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = _info?['user'];
    return Scaffold(
      backgroundColor: const Color(0xFF0E0C10),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0C10),
        foregroundColor: Colors.white,
        title: Text(
          user == null ? 'Terminal' : '$user@${widget.gw.kf.serverName}',
          style: Forge.head(18, weight: FontWeight.w700, color: Colors.white),
        ),
        actions: [
          if (!_connected && _info != null && !_needsKey) IconButton(tooltip: 'Connect again', icon: const Icon(Icons.refresh_rounded), onPressed: _start),
          PopupMenuButton<String>(
            onSelected: (_) => _removeKey(),
            itemBuilder: (_) => [const PopupMenuItem(value: 'remove', child: Text('Remove this phone\'s SSH key'))],
          ),
        ],
      ),
      body: SafeArea(
        child: _error != null
            ? EmptyState(
                icon: Icons.terminal_rounded,
                text: _error!,
                action: FilledButton(onPressed: _start, child: const Text('Try again')),
              )
            : _needsKey
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Bubble(Icons.key_rounded, Forge.ember, size: 64),
                      const SizedBox(height: 18),
                      Text(
                        'SSH from this phone',
                        style: Forge.head(22, weight: FontWeight.w700, color: Colors.white),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'The phone makes its own key and the server accepts it for $user, only through the app. '
                        'SSH still checks it (and asks for a 2FA code if you set one).',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 24),
                      if (_step != null) const CircularProgressIndicator() else GlowButton(onPressed: _allow, child: const Text('Allow SSH from this phone')),
                    ],
                  ),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        TerminalView(_term, focusNode: _focus, autofocus: true, textStyle: const TerminalStyle(fontSize: 13), padding: const EdgeInsets.all(6)),
                        if (_step != null)
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(),
                                const SizedBox(height: 12),
                                Text(_step!, style: const TextStyle(color: Colors.white70)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  _Keys(ctrl: _ctrl, onCtrl: () => setState(() => _ctrl = !_ctrl), onSend: _send),
                ],
              ),
      ),
    );
  }
}

/// The keys a phone keyboard lacks.
class _Keys extends StatelessWidget {
  final bool ctrl;
  final VoidCallback onCtrl;
  final void Function(String) onSend;
  const _Keys({required this.ctrl, required this.onCtrl, required this.onSend});

  @override
  Widget build(BuildContext context) {
    Widget k(String label, VoidCallback onTap, {bool on = false}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: on ? Forge.ember : const Color(0xFF27222C),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 42),
            height: 38,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              label,
              style: TextStyle(color: on ? const Color(0xFF1A0E05) : Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
    return Container(
      color: const Color(0xFF19161C),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            k('Esc', () => onSend('\x1b')),
            k('Tab', () => onSend('\t')),
            k('Ctrl', onCtrl, on: ctrl),
            k('↑', () => onSend('\x1b[A')),
            k('↓', () => onSend('\x1b[B')),
            k('←', () => onSend('\x1b[D')),
            k('→', () => onSend('\x1b[C')),
            k('^C', () => onSend('\x03')),
            k('|', () => onSend('|')),
            k('/', () => onSend('/')),
            k('-', () => onSend('-')),
            k('~', () => onSend('~')),
          ],
        ),
      ),
    );
  }
}
