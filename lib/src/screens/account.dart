import 'package:material_ui/material_ui.dart';

import '../about.dart';
import '../api.dart';
import '../app_state.dart';
import '../ui.dart';

String _date(num? t) {
  if (t == null) return 'never';
  final d = DateTime.fromMillisecondsSinceEpoch((t * 1000).round());
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class AccountTab extends StatelessWidget {
  final Gateway gw;
  const AccountTab({super.key, required this.gw});

  @override
  Widget build(BuildContext context) => Loader<Map>(
    load: () async => await gw.get('/api/v1/me') as Map,
    builder: (context, me, reload) {
      final devices = ((me['devices'] as List?) ?? []).cast<Map>();
      return ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text('${me['user']}'),
            subtitle: Text('${me['role'] == 'admin' ? 'Admin' : 'Family'} · on this phone as "${me['device']}"'),
          ),
          Section('Your devices', [
            for (final d in devices)
              ListTile(
                dense: true,
                leading: Icon(d['revoked'] != null ? Icons.block : Icons.smartphone),
                title: Text('${d['name']}${d['name'] == me['device'] ? ' (this one)' : ''}'),
                subtitle: Text(d['revoked'] != null ? 'revoked' : 'last seen ${_date(d['last_seen'] as num?)}'),
              ),
            const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 8), child: Text('Lost a phone? On the server: sudo sf-gateway device revoke USER DEVICE')),
          ]),
          if (gw.isAdmin)
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Activity'),
              subtitle: const Text('Sign-ins, requests and changes'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _AuditScreen(gw: gw))),
            ),
          ListTile(
            leading: const Icon(Icons.password),
            title: const Text('Change password'),
            subtitle: const Text('Your other devices are signed out'),
            onTap: () => _changePassword(context, gw),
          ),
          ListTile(leading: const Icon(Icons.info_outline), title: const Text('About'), onTap: () => showAbout(context)),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            subtitle: const Text('The password is needed again'),
            onTap: () => AppScope.of(context).signOut(),
          ),
        ],
      );
    },
  );
}

Future<void> _changePassword(BuildContext context, Gateway gw) async {
  final cur = TextEditingController(), a = TextEditingController(), b = TextEditingController();
  String? err;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        Future<void> save() async {
          if (a.text.length < 10) return set(() => err = 'At least 10 characters');
          if (a.text != b.text) return set(() => err = 'The two new passwords differ');
          try {
            await gw.post('/api/v1/me/password', {'current': cur.text, 'new': a.text});
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted) toast(context, 'Password changed. Your other devices sign in again with it.');
          } catch (e) {
            set(() => err = errText(e));
          }
        }

        InputDecoration deco(String label) => InputDecoration(labelText: label, border: const OutlineInputBorder());
        return AlertDialog(
          title: const Text('Change password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: cur, obscureText: true, autofocus: true, decoration: deco('Current password')),
              const SizedBox(height: 12),
              TextField(controller: a, obscureText: true, decoration: deco('New password')),
              const SizedBox(height: 12),
              TextField(controller: b, obscureText: true, decoration: deco('New password again'), onSubmitted: (_) => save()),
              if (err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(err!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(onPressed: save, child: const Text('Change')),
          ],
        );
      },
    ),
  );
}

class _AuditScreen extends StatelessWidget {
  final Gateway gw;
  const _AuditScreen({required this.gw});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Activity')),
    body: Loader<List>(
      load: () async => await gw.get('/api/v1/audit?n=200') as List,
      builder: (context, rows, reload) => ListView.separated(
        itemCount: rows.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final r = rows[i] as Map;
          final at = DateTime.fromMillisecondsSinceEpoch(((r['at'] as num) * 1000).round());
          final failed = '${r['action']}'.contains('failed');
          return ListTile(
            dense: true,
            leading: Icon(failed ? Icons.warning_amber : Icons.circle_outlined, size: 18, color: failed ? Theme.of(context).colorScheme.error : null),
            title: Text('${r['action']} · ${r['user']}${r['device'] != null ? ' on ${r['device']}' : ''}'),
            subtitle: Text(
              '${at.toString().substring(0, 16)} · ${r['ip'] ?? ''}${r['detail'] != null ? '\n${r['detail']}' : ''}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          );
        },
      ),
    ),
  );
}
