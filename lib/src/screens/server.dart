import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';

/// The server's settings. A change is a plan first (a dry run on the server), shown in full;
/// only "Apply" with that plan's approval runs it.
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

  Future<void> _edit(Map s) async {
    final key = '${s['key']}';
    final secret = s['secret'] == true;
    final ctl = TextEditingController(text: _changes[key] ?? (secret ? '' : '${s['value']}'));
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(key, style: const TextStyle(fontFamily: 'monospace')),
        content: TextField(
          controller: ctl,
          autofocus: true,
          obscureText: secret,
          decoration: InputDecoration(helperText: secret ? 'A secret: leave empty to keep the current one' : null, border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('Change')),
        ],
      ),
    );
    if (v == null || (secret && v.isEmpty)) return;
    setState(() => v == '${s['value']}' && !secret ? _changes.remove(key) : _changes[key] = v);
  }

  Future<void> _plan() async {
    final changes = Map<String, String>.from(_changes);
    final res = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => PlanScreen(gw: widget.gw, changes: changes)));
    if (res == true) {
      setState(() {
        _changes.clear();
        _k = UniqueKey();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: _changes.isEmpty
            ? null
            : FloatingActionButton.extended(onPressed: _plan, icon: const Icon(Icons.fact_check_outlined), label: Text('Review ${_changes.length} change${_changes.length == 1 ? '' : 's'}')),
        body: Loader<Map>(
          key: _k,
          load: () async => await widget.gw.get('/api/v1/config') as Map,
          builder: (context, d, reload) {
            final all = ((d['settings'] as List?) ?? []).cast<Map>();
            final shown = all.where((s) => _filter.isEmpty || '${s['key']} ${s['value']}'.toLowerCase().contains(_filter.toLowerCase())).toList();
            final newKey = _filter.trim().toUpperCase();
            final canAdd = RegExp(r'^[A-Z][A-Z0-9_]{1,63}$').hasMatch(newKey) && !all.any((s) => s['key'] == newKey) && !_changes.containsKey(newKey);
            final added = _changes.keys.where((k) => !all.any((s) => s['key'] == k)).toList();
            return ListView(padding: const EdgeInsets.only(bottom: 96), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: SearchBar(hintText: 'Find a setting', leading: const Icon(Icons.search), onChanged: (v) => setState(() => _filter = v)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Text('${d['path']} · tap a setting to change it; nothing changes until you approve the plan.', style: Theme.of(context).textTheme.bodySmall),
              ),
              for (final k in added)
                ListTile(
                  dense: true,
                  title: Text(k, style: const TextStyle(fontFamily: 'monospace')),
                  subtitle: Text('new: ${RegExp(r'PASS|TOKEN|SECRET|KEY|HASH').hasMatch(k) ? '•••' : _changes[k]}', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
                  trailing: IconButton(icon: const Icon(Icons.undo), onPressed: () => setState(() => _changes.remove(k))),
                  onTap: () => _edit({'key': k, 'value': '', 'secret': RegExp(r'PASS|TOKEN|SECRET|KEY|HASH').hasMatch(k)}),
                ),
              if (canAdd)
                ListTile(
                  leading: const Icon(Icons.add),
                  title: Text('Add $newKey', style: const TextStyle(fontFamily: 'monospace')),
                  subtitle: const Text('Not in the config yet (every setting is in config.example.env)'),
                  onTap: () => _edit({'key': newKey, 'value': '', 'secret': RegExp(r'PASS|TOKEN|SECRET|KEY|HASH').hasMatch(newKey)}),
                ),
              for (final s in shown)
                ListTile(
                  dense: true,
                  title: Text('${s['key']}', style: const TextStyle(fontFamily: 'monospace')),
                  subtitle: Text(_changes.containsKey(s['key']) ? (s['secret'] == true ? '••• (new)' : '→ ${_changes[s['key']]}') : '${s['value']}',
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: _changes.containsKey(s['key']) ? TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600) : null),
                  trailing: _changes.containsKey(s['key']) ? IconButton(icon: const Icon(Icons.undo), onPressed: () => setState(() => _changes.remove(s['key']))) : null,
                  onTap: () => _edit(s),
                ),
            ]);
          },
        ),
      );
}

class PlanScreen extends StatefulWidget {
  final Gateway gw;
  final Map<String, String> changes;
  const PlanScreen({super.key, required this.gw, required this.changes});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  Map? _plan;
  String? _token, _error, _job;
  Map? _jobState;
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
      final r = await widget.gw.post('/api/v1/plan', {'set': widget.changes}) as Map;
      setState(() {
        _plan = r['plan'] as Map?;
        _token = r['approval_token'] as String?;
      });
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _apply() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apply this plan?'),
        content: const Text('serverforge makes exactly these changes on the server now. Changes to SSH, the firewall or published services can cut connections.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Apply')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await widget.gw.post('/api/v1/apply', {'approval_token': _token}) as Map;
      setState(() => _job = r['job'] as String?);
      _poll = Timer.periodic(const Duration(seconds: 3), (_) => _check());
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _check() async {
    try {
      final j = await widget.gw.get('/api/v1/jobs/$_job') as Map;
      if (!mounted) return;
      setState(() => _jobState = j);
      if (j['finished'] != null) _poll?.cancel();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final mono = const TextStyle(fontFamily: 'monospace', fontSize: 12);
    final modules = ((_plan?['modules'] as List?) ?? []).cast<Map>();
    final j = _jobState;
    final report = j?['report'] as Map?;
    return Scaffold(
      appBar: AppBar(title: Text(_job == null ? 'The plan' : 'Applying')),
      body: _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
          : _plan == null
              ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(height: 16), Text('Dry run on the server…')]))
              : ListView(padding: const EdgeInsets.only(bottom: 96), children: [
                  Section('Settings', [
                    for (final e in widget.changes.entries)
                      ListTile(dense: true, title: Text(e.key, style: mono), subtitle: Text(RegExp(r'PASS|TOKEN|SECRET|KEY|HASH').hasMatch(e.key) ? '•••' : e.value)),
                  ]),
                  if (_job == null)
                    Section('What would change', [
                      for (final m in modules)
                        ExpansionTile(
                          title: Text('${m['name']}'),
                          subtitle: Text('${((m['changes'] as List?) ?? []).length} change(s)'),
                          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          children: [SelectableText(((m['changes'] as List?) ?? ['nothing']).join('\n'), style: mono)],
                        ),
                    ]),
                  if (_job != null)
                    Section(j == null ? 'Started' : (j['finished'] == null ? 'Running…' : (report?['ok'] == true ? 'Done' : 'Finished with problems')), [
                      if (j?['finished'] == null) const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
                      if (report != null && (report['failed'] as List? ?? []).isNotEmpty) ListTile(title: Text('Failed: ${(report['failed'] as List).join(', ')}')),
                      if (report != null && report['reboot_required'] == true) const ListTile(leading: Icon(Icons.restart_alt), title: Text('The server needs a reboot (do it when it suits you).')),
                      for (final s in ((report?['manual_steps'] as List?) ?? []).cast<Map>())
                        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: SelectableText('${s['text']}', style: mono)),
                      if (j != null && '${j['log']}'.isNotEmpty)
                        ExpansionTile(title: const Text('Log'), childrenPadding: const EdgeInsets.all(12), children: [
                          SelectableText(const LineSplitter().convert('${j['log']}').reversed.take(80).toList().reversed.join('\n'), style: mono),
                        ]),
                    ]),
                ]),
      floatingActionButton: _token != null && _job == null
          ? FloatingActionButton.extended(onPressed: _apply, icon: const Icon(Icons.check), label: const Text('Apply'))
          : (j?['finished'] != null ? FloatingActionButton.extended(onPressed: () => Navigator.pop(context, true), icon: const Icon(Icons.done), label: const Text('Close')) : null),
    );
  }
}
