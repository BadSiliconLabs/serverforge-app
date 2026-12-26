import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'server.dart' show PlanScreen;

/// Where the backups go, as a short wizard: Backblaze B2, S3 storage, or a friend's server over SFTP. The storage's keys
/// go to the server (root-only, /etc/restic/env.local) and stay there; RESTIC_REPOSITORY then changes through the usual
/// plan, approve, apply. For SFTP the server makes a key of its own: its public half goes into authorized_keys on the
/// friend's server, and the friend's server is known by the fingerprint the user confirms.
class BackupTargetScreen extends StatefulWidget {
  final Gateway gw;
  const BackupTargetScreen({super.key, required this.gw});
  @override
  State<BackupTargetScreen> createState() => _BackupTargetScreenState();
}

class _BackupTargetScreenState extends State<BackupTargetScreen> {
  String _kind = 'b2';
  final _f = <String, TextEditingController>{};
  bool _busy = false;
  String? _error, _publicKey, _fingerprint;
  List<String> _fingerprints = const [];

  TextEditingController _c(String k) => _f.putIfAbsent(k, TextEditingController.new);

  @override
  void dispose() {
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _body([Map<String, dynamic> extra = const {}]) => {
    'kind': _kind,
    for (final e in _f.entries)
      if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
    ...extra,
  };

  Future<void> _send([Map<String, dynamic> extra = const {}]) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.gw.post('/api/v1/backups/target', _body(extra)) as Map;
      if (!mounted) return;
      if (r['set'] is Map) {
        final set = (r['set'] as Map).map((k, v) => MapEntry('$k', '$v'));
        final mods = (r['modules'] as List?)?.map((e) => '$e').toList();
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => PlanScreen(gw: widget.gw, changes: set, modules: mods),
          ),
        );
        return;
      }
      setState(() {
        _publicKey = r['public_key'] as String?;
        _fingerprints = ((r['fingerprints'] as List?) ?? const []).map((e) => '$e').toList();
        _fingerprint = null;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(String key, String label, {String? hint, bool secret = false, TextInputType? type}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: _c(key),
      obscureText: secret,
      autocorrect: false,
      enableSuggestions: !secret,
      keyboardType: type,
      enabled: !_busy && _publicKey == null,
      decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final note = TextStyle(color: cs.onSurfaceVariant, fontSize: 13);
    return Scaffold(
      appBar: AppBar(title: const Text('A copy elsewhere')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'b2', label: Text('Backblaze B2')),
              ButtonSegment(value: 's3', label: Text('S3')),
              ButtonSegment(value: 'sftp', label: Text('A friend\'s server')),
            ],
            selected: {_kind},
            onSelectionChanged: _busy || _publicKey != null ? null : (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 16),
          ...switch (_kind) {
            'b2' => [
              Text('Make a private bucket and an application key for it at backblaze.com, then fill them in.', style: note),
              const SizedBox(height: 12),
              _field('bucket', 'Bucket', hint: 'my-forge-backups'),
              _field('key_id', 'Key ID'),
              _field('key', 'Application key', secret: true),
            ],
            's3' => [
              Text('Any S3 storage (Wasabi, Scaleway, Hetzner, AWS, MinIO...): its address, a bucket, and a key for it.', style: note),
              const SizedBox(height: 12),
              _field('endpoint', 'Address', hint: 's3.eu-central-1.wasabisys.com', type: TextInputType.url),
              _field('bucket', 'Bucket'),
              _field('region', 'Region (if it asks for one)'),
              _field('access_key', 'Access key'),
              _field('secret_key', 'Secret key', secret: true),
            ],
            _ => [
              Text(
                'A server at a friend\'s or family\'s house with SSH: an account there for the backups, and a folder. '
                'No password: this server gets a key of its own, which they add to that account.',
                style: note,
              ),
              const SizedBox(height: 12),
              _field('host', 'Their server', hint: 'friends-house.example.org', type: TextInputType.url),
              _field('port', 'SSH port', hint: '22', type: TextInputType.number),
              _field('user', 'Account', hint: 'backup'),
              _field('path', 'Folder', hint: '/srv/backups/forge'),
            ],
          },
          Text('Everything is encrypted on this server before it leaves; the keys stay root-only on the server.', style: note),
          if (_publicKey != null) ..._sftpStep2(context),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: const TextStyle(color: Forge.bad)),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy || (_publicKey != null && _fingerprint == null)
                ? null
                : () => _send(_publicKey == null ? const {} : {'step': 'save', 'fingerprint': _fingerprint}),
            icon: _busy ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.arrow_forward_rounded),
            label: Text(_kind == 'sftp' && _publicKey == null ? 'Next' : 'Check, then show the plan'),
          ),
          if (_publicKey != null) TextButton(onPressed: _busy ? null : () => setState(() => _publicKey = null), child: const Text('Back')),
        ],
      ),
    );
  }

  List<Widget> _sftpStep2(BuildContext context) => [
    const SizedBox(height: 20),
    Text('1. Add this server\'s key on theirs', style: Theme.of(context).textTheme.titleMedium),
    const SizedBox(height: 6),
    Text('One line, to ~/.ssh/authorized_keys of the ${_c('user').text.trim()} account there:'),
    const SizedBox(height: 8),
    Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
      child: SelectableText(_publicKey!, style: mono.copyWith(fontSize: 12)),
    ),
    Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        icon: const Icon(Icons.copy_rounded, size: 18),
        label: const Text('Copy'),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: _publicKey!));
          if (mounted) toast(this.context, 'Copied');
        },
      ),
    ),
    const SizedBox(height: 8),
    Text('2. Is this their server?', style: Theme.of(context).textTheme.titleMedium),
    const SizedBox(height: 6),
    const Text(
      'Ask them for its fingerprint (on their server: ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub) and tap the one that matches. '
      'If none does, stop: something is in between.',
    ),
    const SizedBox(height: 8),
    if (_fingerprints.isEmpty) const Text('Their server did not answer on that port.', style: TextStyle(color: Forge.bad)),
    RadioGroup<String>(
      groupValue: _fingerprint,
      onChanged: (v) => setState(() => _fingerprint = v),
      child: Column(
        children: [
          for (final fp in _fingerprints)
            RadioListTile<String>(
              value: fp,
              contentPadding: EdgeInsets.zero,
              title: Text(fp, style: mono.copyWith(fontSize: 12)),
            ),
        ],
      ),
    ),
  ];
}
