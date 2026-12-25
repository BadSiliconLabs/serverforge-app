import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';

import '../about.dart';
import '../api.dart';
import '../app_state.dart';
import '../background.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'people.dart';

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
      final cs = Theme.of(context).colorScheme;
      final name = '${me['user']}';
      final admin = me['role'] == 'admin';
      return ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Row(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: Forge.glow,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Forge.ember.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
                  ),
                  child: Text(
                    name.isEmpty ? '?' : name[0].toUpperCase(),
                    style: Forge.head(30, weight: FontWeight.w700, color: const Color(0xFF1A0E05)),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: Forge.head(26, weight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(99)),
                            child: Text(
                              admin ? 'Admin' : 'Family',
                              style: TextStyle(color: cs.onPrimaryContainer, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'on "${me['device']}"',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (gw.isAdmin) _AlertsSwitch(gw: gw),
          Section('Your devices', [
            for (final d in devices)
              ListTile(
                dense: true,
                leading: Icon(d['revoked'] != null ? Icons.block_rounded : Icons.smartphone_rounded, color: d['name'] == me['device'] ? cs.primary : null),
                title: Text('${d['name']}${d['name'] == me['device'] ? ' (this one)' : ''}'),
                subtitle: Text(d['revoked'] != null ? 'revoked' : 'last seen ${_date(d['last_seen'] as num?)}'),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text('Lost a phone? On the server: sudo sf-gateway device revoke USER DEVICE', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            ),
          ]),
          Card(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                if (gw.isAdmin)
                  NavTile(
                    icon: Icons.group_rounded,
                    color: const Color(0xFF8E5CF6),
                    title: 'People',
                    subtitle: 'Add family, a keyfile for a new phone, a new password',
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PeopleScreen(gw: gw))),
                  ),
                if (gw.isAdmin)
                  NavTile(
                    icon: Icons.history_rounded,
                    color: const Color(0xFF6366F1),
                    title: 'Activity',
                    subtitle: 'Sign-ins, requests and changes',
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _AuditScreen(gw: gw))),
                  ),
                NavTile(
                  icon: Icons.password_rounded,
                  color: const Color(0xFF14B8A6),
                  title: 'Change password',
                  subtitle: 'Your other devices are signed out',
                  onTap: () => _changePassword(context, gw),
                ),
                NavTile(icon: Icons.info_outline_rounded, color: const Color(0xFF64748B), title: 'About', onTap: () => showAbout(context)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: cs.error,
                side: BorderSide(color: cs.error.withValues(alpha: 0.5)),
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign out'),
              onPressed: () => AppScope.of(context).signOut(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'The password is needed again',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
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

        InputDecoration deco(String label) => InputDecoration(labelText: label);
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

/// Alerts on this phone, and the home-screen widget: a read-only watch token for the background check.
class _AlertsSwitch extends StatefulWidget {
  final Gateway gw;
  const _AlertsSwitch({required this.gw});
  @override
  State<_AlertsSwitch> createState() => _AlertsSwitchState();
}

class _AlertsSwitchState extends State<_AlertsSwitch> {
  bool? _on;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Watch.watching(widget.gw.kf.serverId).then((v) => mounted ? setState(() => _on = v) : null);
  }

  Future<void> _set(bool on) async {
    setState(() => _busy = true);
    try {
      if (on) {
        final r = await widget.gw.post('/api/v1/me/watch') as Map;
        await Watch.add(widget.gw.kf, widget.gw.caPem, '${r['watch']}');
      } else {
        await Watch.remove(widget.gw.kf.serverId);
      }
      if (mounted) setState(() => _on = on);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        SwitchListTile(
          secondary: const Bubble(Icons.notifications_active_rounded, Color(0xFFF59E0B), size: 40),
          title: const Text('Alerts on this phone'),
          subtitle: const Text('A notification when something needs you (checked every 15 minutes), and the home-screen widget'),
          value: _on ?? false,
          onChanged: _on == null || _busy ? null : _set,
        ),
        if (_on == true)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: TextButton.icon(
                onPressed: () => HomeWidget.requestPinWidget(qualifiedAndroidName: 'org.serverforge.serverforge_app.ServerWidget'),
                icon: const Icon(Icons.widgets_rounded),
                label: const Text('Put the widget on the home screen'),
              ),
            ),
          ),
      ],
    ),
  );
}
