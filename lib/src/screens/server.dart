import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'backups.dart';
import 'files.dart';
import 'plugins.dart';
import 'terminal_screen.dart';

/// The settings that steer each risky module (a change to one makes that module's warning show).
const _riskyKeys = {
  'ssh': ['SSH_PORT', 'SSH_PASSWORD_AUTH', 'SSH_PERMIT_ROOT', 'SSH_ALLOW_USERS', 'ADMIN_PUBKEY'],
  'ssh2fa': ['SSH_2FA'],
  'firewall': ['FW_'],
  'links': ['NET_LINKS', 'EXPOSE_'],
  'raid': ['RAID_'],
  'pool': ['POOL_'],
  'user': ['ADMIN_'],
};

/// Modules whose changes can cut you off, or erase data: named before Apply (AGENTS.md "Hard stops").
const _risky = {
  'ssh': 'SSH: a mistake can lock everyone out. Keep another way in until you have logged in again.',
  'ssh2fa': 'SSH logins will need a code from your phone.',
  'firewall': 'The firewall: what can reach the server changes.',
  'links': 'How the server answers on each connection changes.',
  'raid': 'RAID: this ERASES the disks it is given.',
  'pool': 'The disk pool and its mounts change.',
  'user': 'The admin account changes.',
};

/// The server's settings. A change becomes a plan first (a dry run on the server) and runs only when
/// you apply that plan.
class ServerTab extends StatefulWidget {
  final Gateway gw;
  const ServerTab({super.key, required this.gw});
  @override
  State<ServerTab> createState() => _ServerTabState();
}

class _ServerTabState extends State<ServerTab> {
  final Map<String, String> _changes = {};
  String _filter = '';
  Key _k = UniqueKey();

  Future<void> _edit(String key, {String current = '', bool secret = false}) async {
    final ctl = TextEditingController(text: _changes[key] ?? (secret ? '' : current));
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(key, style: mono),
        content: TextField(
          controller: ctl,
          autofocus: true,
          obscureText: secret,
          onSubmitted: (t) => Navigator.pop(ctx, t),
          decoration: InputDecoration(border: const OutlineInputBorder(), helperText: secret ? 'Leave empty to keep the current value' : null),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('Save')),
        ],
      ),
    );
    if (v == null || (secret && v.isEmpty)) return;
    setState(() => (!secret && v == current) ? _changes.remove(key) : _changes[key] = v);
  }

  Future<void> _review() async {
    final applied = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlanScreen(gw: widget.gw, changes: Map.of(_changes)),
      ),
    );
    if (applied == true) {
      setState(() {
        _changes.clear();
        _k = UniqueKey();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      floatingActionButton: _changes.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _review,
              icon: const Icon(Icons.fact_check_outlined),
              label: Text('Review ${plural(_changes.length, 'change')}'),
            ),
      body: Loader<Map>(
        key: _k,
        load: () async => await widget.gw.get('/api/v1/config') as Map,
        builder: (context, d, reload) {
          final all = ((d['settings'] as List?) ?? const []).cast<Map>();
          final current = {for (final s in all) '${s['key']}': s};
          final q = _filter.trim();
          final shown = all.where((s) => q.isEmpty || '${s['key']} ${s['value']}'.toLowerCase().contains(q.toLowerCase())).toList();
          final newKey = q.toUpperCase();
          final canAdd = RegExp(r'^[A-Z][A-Z0-9_]{1,63}$').hasMatch(newKey) && !current.containsKey(newKey) && !_changes.containsKey(newKey);

          Widget row(String key, {required bool secret, String value = ''}) {
            final changed = _changes.containsKey(key);
            final show = changed ? (secret ? '••• (new)' : _changes[key]!) : value;
            return ListTile(
              dense: true,
              title: Text(key, style: mono),
              subtitle: Text(
                show.isEmpty ? '(empty)' : show,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: changed ? TextStyle(color: cs.primary, fontWeight: FontWeight.w600) : null,
              ),
              trailing: changed ? IconButton(icon: const Icon(Icons.undo), tooltip: 'Undo', onPressed: () => setState(() => _changes.remove(key))) : null,
              onTap: () => _edit(key, current: value, secret: secret),
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              Card(
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    NavTile(
                      icon: Icons.terminal_rounded,
                      color: const Color(0xFF334155),
                      title: 'Terminal',
                      subtitle: 'SSH into the server, from anywhere the app works',
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(gw: widget.gw))),
                    ),
                    NavTile(
                      icon: Icons.folder_shared_rounded,
                      color: const Color(0xFF0EA5E9),
                      title: 'Files',
                      subtitle: 'The NAS shares: browse them, save a file on this phone',
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FilesScreen(gw: widget.gw))),
                    ),
                    NavTile(
                      icon: Icons.backup_rounded,
                      color: Forge.okDeep,
                      title: 'Backups',
                      subtitle: 'The last one, where they go, what a copy elsewhere costs',
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BackupsScreen(gw: widget.gw))),
                    ),
                    NavTile(
                      icon: Icons.extension_rounded,
                      color: const Color(0xFF8E5CF6),
                      title: 'Plugins',
                      subtitle: 'Jellyfin, Navidrome, Nextcloud, CrowdSec, qBittorrent',
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PluginsScreen(gw: widget.gw))),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: SearchBar(hintText: 'Find or add a setting', leading: const Icon(Icons.search), onChanged: (v) => setState(() => _filter = v)),
              ),
              if (_changes.isNotEmpty)
                Section('Your changes', [
                  for (final k in _changes.keys)
                    row(k, secret: current[k]?['secret'] == true || isSecretKey(k), value: current.containsKey(k) ? '${current[k]!['value']}' : ''),
                ], trailing: TextButton(onPressed: () => setState(_changes.clear), child: const Text('Discard'))),
              if (canAdd)
                ListTile(
                  leading: const Icon(Icons.add),
                  title: Text('Add $newKey', style: mono),
                  subtitle: const Text('Not in the config yet. Every setting is described in config.example.env.'),
                  onTap: () => _edit(newKey, secret: isSecretKey(newKey)),
                ),
              Section('Settings', [
                for (final s in shown)
                  if (!_changes.containsKey(s['key'])) row('${s['key']}', secret: s['secret'] == true, value: '${s['value']}'),
                if (shown.isEmpty && !canAdd && !_changes.keys.any((k) => k.contains(newKey))) const ListTile(title: Text('No setting matches')),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Text('${d['path']}', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                ),
              ]),
            ],
          );
        },
      ),
    );
  }
}

class PlanScreen extends StatefulWidget {
  final Gateway gw;
  final Map<String, String> changes;
  final List<String>? modules; // only these modules run (an add-on's settings); null: the whole config
  const PlanScreen({super.key, required this.gw, required this.changes, this.modules});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  Map? _plan, _job;
  String? _token, _error, _jobId;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _makePlan();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _makePlan() async {
    try {
      final r = await widget.gw.post('/api/v1/plan', {'set': widget.changes, 'modules': ?widget.modules}) as Map;
      setState(() {
        _plan = r['plan'] as Map?;
        _token = r['approval_token'] as String?;
      });
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    }
  }

  List<Map> get _modules => ((_plan?['modules'] as List?) ?? const []).cast<Map>();
  List<String> _changesOf(Map m) => ((m['changes'] as List?) ?? const []).map((e) => '$e').toList();

  /// Files a module would rewrite: real changes. Everything else in a dry run is commands serverforge
  /// runs on every run anyway (ufw allow, mkdir -p, systemctl enable...), which change nothing that is right.
  List<String> _writesOf(Map m) => _changesOf(m).where((c) => c.startsWith('would ')).toList();

  /// Risky modules this plan really touches: their files change, or one of their settings does.
  List<String> get _riskyHere => [
    for (final m in _modules)
      if (_risky.containsKey(m['name']) && (_writesOf(m).isNotEmpty || widget.changes.keys.any((k) => (_riskyKeys[m['name']] ?? const []).any(k.startsWith))))
        '${m['name']}',
  ];

  Future<void> _apply() async {
    final risky = _riskyHere;
    final ok = await confirm(
      context,
      'Apply this plan?',
      risky.isEmpty
          ? 'serverforge makes these changes on the server now.'
          : 'serverforge makes these changes on the server now, including:\n\n${risky.map((m) => '• ${_risky[m]}').join('\n')}',
      'Apply',
    );
    if (ok != true) return;
    try {
      final r = await widget.gw.post('/api/v1/apply', {'approval_token': _token}) as Map;
      setState(() => _jobId = r['job'] as String?);
      _poll = Timer.periodic(const Duration(seconds: 3), (_) => _check());
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _check() async {
    try {
      final j = await widget.gw.get('/api/v1/jobs/$_jobId') as Map;
      if (!mounted) return;
      setState(() => _job = j);
      if (j['finished'] != null) _poll?.cancel();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final changing = _modules.where((m) => _writesOf(m).isNotEmpty).toList();
    final routine = _modules.where((m) => _writesOf(m).isEmpty && _changesOf(m).isNotEmpty).toList();
    final report = _job?['report'] as Map?;
    final done = _job?['finished'] != null;

    Widget body;
    if (_error != null) {
      body = EmptyState(icon: Icons.block, text: _error!);
    } else if (_plan == null) {
      body = const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(height: 16), Text('Dry run on the server…')]),
      );
    } else if (_jobId == null) {
      body = ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          Section('Settings', [
            for (final e in widget.changes.entries)
              ListTile(
                dense: true,
                title: Text(e.key, style: mono),
                subtitle: Text(isSecretKey(e.key) ? '•••' : (e.value.isEmpty ? '(empty)' : e.value)),
              ),
          ]),
          for (final m in _riskyHere)
            Card.filled(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              color: cs.errorContainer,
              child: ListTile(leading: const Icon(Icons.warning_amber), title: Text(_risky[m]!)),
            ),
          Section(changing.isEmpty ? 'No files on the server change' : 'Files that would change', [
            if (changing.isEmpty) const ListTile(dense: true, title: Text('Only the config is saved. Modules that read the setting pick it up when they run.')),
            for (final m in changing)
              ExpansionTile(
                shape: const Border(),
                title: Text('${m['name']}'),
                subtitle: Text(plural(_writesOf(m).length, 'file')),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [SelectableText(_changesOf(m).join('\n'), style: mono)],
              ),
          ]),
          if (routine.isNotEmpty)
            Card.outlined(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                shape: const Border(),
                title: const Text('Re-applied, as on every run'),
                subtitle: Text('${plural(routine.length, 'module')}: commands that keep things as they are'),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final m in routine) SelectableText('${m['name']}\n  ${_changesOf(m).join('\n  ')}\n', style: mono)],
              ),
            ),
        ],
      );
    } else {
      final failed = ((report?['failed'] as List?) ?? const []).map((e) => '$e').toList();
      final title = !done ? 'Running…' : (report?['ok'] == true ? 'Done' : 'Finished with problems');
      body = ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          Section(title, [
            if (!done) const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 16), child: LinearProgressIndicator()),
            if (failed.isNotEmpty)
              ListTile(
                leading: Icon(Icons.error, color: cs.error),
                title: Text('Failed: ${failed.join(', ')}'),
              ),
            if (report?['reboot_required'] == true)
              const ListTile(
                leading: Icon(Icons.restart_alt),
                title: Text('The server needs a reboot'),
                subtitle: Text('Do it when it suits you; the app does not reboot it.'),
              ),
            if (done && failed.isEmpty && report?['ok'] == true) const ListTile(leading: Icon(Icons.check_circle), title: Text('Every module finished')),
          ]),
          for (final s in ((report?['manual_steps'] as List?) ?? const []).cast<Map>())
            Section('To do: ${s['module']}', [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: SelectableText('${s['text']}', style: mono),
              ),
            ]),
          if ('${_job?['log'] ?? ''}'.isNotEmpty)
            Card.outlined(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                shape: const Border(),
                title: const Text('Log'),
                childrenPadding: const EdgeInsets.all(12),
                children: [SelectableText(const LineSplitter().convert('${_job!['log']}').reversed.take(80).toList().reversed.join('\n'), style: mono)],
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(_jobId == null ? 'Review' : 'Applying')),
      body: body,
      floatingActionButton: _token != null && _jobId == null
          ? FloatingActionButton.extended(onPressed: _apply, icon: const Icon(Icons.check), label: const Text('Apply'))
          : (done
                ? FloatingActionButton.extended(onPressed: () => Navigator.pop(context, true), icon: const Icon(Icons.done), label: const Text('Close'))
                : null),
    );
  }
}
