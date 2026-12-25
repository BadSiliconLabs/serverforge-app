import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

String _day(num? t) {
  if (t == null) return 'never';
  final d = DateTime.fromMillisecondsSinceEpoch((t * 1000).round());
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// The people on this server (admins): add family, a keyfile for a new phone, a new password, revoke, remove.
class PeopleScreen extends StatefulWidget {
  final Gateway gw;
  const PeopleScreen({super.key, required this.gw});
  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  Key _k = UniqueKey();
  void _reload() => setState(() => _k = UniqueKey());

  Future<void> _add() async {
    final name = TextEditingController();
    var role = 'family';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Add someone'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. maria (lower-case)'),
              ),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'family', label: Text('Family'), icon: Icon(Icons.family_restroom_rounded)),
                  ButtonSegment(value: 'admin', label: Text('Admin'), icon: Icon(Icons.shield_rounded)),
                ],
                selected: {role},
                onSelectionChanged: (v) => set(() => role = v.first),
              ),
              const SizedBox(height: 10),
              Text(
                role == 'family'
                    ? 'Family: films, shows, music and books, and their own accounts in the apps. Nothing about the server.'
                    : 'Admin: everything you can do, the server included.',
                style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant, fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final r = await widget.gw.post('/api/v1/users', {'name': name.text.trim().toLowerCase(), 'role': role, 'device': 'phone'}) as Map;
      if (!mounted) return;
      _reload();
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => HandOverScreen(user: '${r['user']}', keyfile: r['keyfile'] as Map, password: r['password'] as String?),
        ),
      );
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _newDevice(Map u) async {
    final c = TextEditingController(text: 'tablet');
    final dev = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('A new device for ${u['name']}'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Device name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim().toLowerCase()), child: const Text('Make its keyfile')),
        ],
      ),
    );
    if (dev == null || dev.isEmpty) return;
    try {
      final r = await widget.gw.post('/api/v1/users/${u['name']}/device', {'device': dev}) as Map;
      if (!mounted) return;
      _reload();
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => HandOverScreen(user: '${u['name']}', keyfile: r['keyfile'] as Map),
        ),
      );
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _password(Map u) async {
    final ok = await confirm(context, 'A new password for ${u['name']}?', 'They are signed out everywhere and sign in again with the new one.', 'New password');
    if (ok != true) return;
    try {
      final r = await widget.gw.post('/api/v1/users/${u['name']}/password') as Map;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${u['name']}\'s new password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectableText('${r['password']}', style: Forge.head(24, weight: FontWeight.w700, spacing: 1)),
              const SizedBox(height: 12),
              const Text('Shown only now. Tell it to them, not in a message others can read.'),
            ],
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))],
        ),
      );
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _revoke(Map u, Map d) async {
    final ok = await confirm(
      context,
      'Revoke ${u['name']}\'s ${d['name']}?',
      'That device is signed out and cannot sign in again (a new keyfile can be made).',
      'Revoke',
    );
    if (ok != true) return;
    try {
      await widget.gw.post('/api/v1/users/${u['name']}/device/${d['name']}/revoke');
      _reload();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _remove(Map u) async {
    final ok = await confirm(
      context,
      'Remove ${u['name']}?',
      'Their account and devices go. Their accounts in Jellyfin and the other apps stay (remove those there).',
      'Remove',
    );
    if (ok != true) return;
    try {
      await widget.gw.post('/api/v1/users/${u['name']}/remove');
      _reload();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('People')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.person_add_rounded), label: const Text('Add someone')),
      body: Loader<List>(
        key: _k,
        load: () async => await widget.gw.get('/api/v1/users') as List,
        builder: (context, people, reload) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              for (final u in people.cast<Map>())
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(16, 8, 4, 4),
                        leading: CircleAvatar(
                          backgroundColor: u['role'] == 'admin' ? Forge.ember : const Color(0xFF8E5CF6),
                          child: Text(
                            '${u['name']}'.substring(0, 1).toUpperCase(),
                            style: Forge.head(18, weight: FontWeight.w700, color: Colors.white),
                          ),
                        ),
                        title: Text('${u['name']}${u['you'] == true ? ' (you)' : ''}', style: Theme.of(context).textTheme.titleMedium),
                        subtitle: Text(u['role'] == 'admin' ? 'Admin' : 'Family'),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) => switch (v) {
                            'device' => _newDevice(u),
                            'password' => _password(u),
                            _ => _remove(u),
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'device', child: Text('A keyfile for another device')),
                            if (u['you'] != true) const PopupMenuItem(value: 'password', child: Text('A new password')),
                            if (u['you'] != true) const PopupMenuItem(value: 'remove', child: Text('Remove')),
                          ],
                        ),
                      ),
                      for (final d in ((u['devices'] as List?) ?? []).cast<Map>())
                        ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.fromLTRB(72, 0, 8, 0),
                          leading: Icon(d['revoked'] != null ? Icons.block_rounded : Icons.smartphone_rounded, size: 20),
                          title: Text('${d['name']}'),
                          subtitle: Text(d['revoked'] != null ? 'revoked' : 'last seen ${_day(d['last_seen'] as num?)}'),
                          trailing: d['revoked'] != null
                              ? null
                              : IconButton(
                                  tooltip: 'Revoke',
                                  icon: Icon(Icons.remove_circle_outline_rounded, color: cs.error),
                                  onPressed: () => _revoke(u, d),
                                ),
                        ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The keyfile (a QR code to scan with the app on their phone) and, for a new account, its password.
/// Shown once: the server keeps neither the private key nor the password.
class HandOverScreen extends StatelessWidget {
  final String user;
  final Map keyfile;
  final String? password;
  const HandOverScreen({super.key, required this.user, required this.keyfile, this.password});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('For $user')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Text(
            'On ${keyfile['device'] == 'phone' ? 'their phone' : 'their ${keyfile['device']}'}: install the serverforge app, '
            'tap Add server > Scan its QR code, and point it here.',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
          Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: QrImageView(data: jsonEncode(keyfile), size: 280, padding: EdgeInsets.zero, backgroundColor: Colors.white),
            ),
          ),
          const SizedBox(height: 18),
          if (password != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'THEIR PASSWORD',
                      style: TextStyle(color: cs.primary, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(password!, style: Forge.head(26, weight: FontWeight.w700, spacing: 1)),
                    const SizedBox(height: 6),
                    Text('They type it after scanning, and can change it in Account.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Forge.bad.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.visibility_off_rounded, color: Forge.bad),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Shown only now: the server keeps neither the key nor the password. The QR code and the password together '
                    'sign in as them, so show them in person, not in a photo or a message.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlowButton(onPressed: () => Navigator.pop(context), child: const Text('Done: they scanned it')),
        ],
      ),
    );
  }
}
