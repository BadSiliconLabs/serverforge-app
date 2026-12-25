import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'themes.dart';

/// The services on the server that have plugins (Jellyfin, Navidrome, Nextcloud, CrowdSec, qBittorrent).
class PluginsScreen extends StatelessWidget {
  final Gateway gw;
  const PluginsScreen({super.key, required this.gw});

  static const _icons = {
    'jellyfin': Icons.live_tv_rounded,
    'navidrome': Icons.library_music_rounded,
    'nextcloud': Icons.cloud_rounded,
    'crowdsec': Icons.shield_rounded,
    'qbittorrent': Icons.travel_explore_rounded,
  };
  static const _colors = {
    'jellyfin': Color(0xFF8E5CF6),
    'navidrome': Color(0xFF3B82F6),
    'nextcloud': Color(0xFF0EA5E9),
    'crowdsec': Color(0xFFF97316),
    'qbittorrent': Color(0xFF2563EB),
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Plugins')),
    body: Loader<List>(
      load: () async => await gw.get('/api/v1/plugins') as List,
      builder: (context, list, reload) {
        final here = list.cast<Map>().where((s) => s['available'] == true).toList();
        if (here.isEmpty) return const EmptyState(icon: Icons.extension_off_outlined, text: 'None of the services with plugins runs on this server.');
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          children: [
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final s in here)
                    NavTile(
                      icon: _icons[s['service']] ?? Icons.extension_rounded,
                      color: _colors[s['service']] ?? Forge.ember,
                      title: '${s['label']}',
                      subtitle: _what(s['service'] as String),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ServicePluginsScreen(gw: gw, service: s),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (here.any((s) => s['service'] == 'jellyfin')) ...[
              const SizedBox(height: 12),
              Card(
                clipBehavior: Clip.antiAlias,
                child: NavTile(
                  icon: Icons.palette_rounded,
                  color: Forge.ember,
                  title: 'Jellyfin theme',
                  subtitle: 'Forge (this app\'s look), a community theme, or Jellyfin\'s own',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => JellyfinThemesScreen(gw: gw))),
                ),
              ),
            ],
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 16, 4, 24),
              child: Text(
                'Plugins are code from outside that runs on your server with the service\'s access: add only what you trust. '
                'What you install or set here is kept: every serverforge run installs it again.',
              ),
            ),
          ],
        );
      },
    ),
  );

  static String _what(String s) => switch (s) {
    'jellyfin' => 'Plugins from Jellyfin\'s catalog, and their settings',
    'navidrome' => '.ndp plugins, their settings and permissions',
    'nextcloud' => 'Apps, and their settings',
    'crowdsec' => 'Collections, parsers and scenarios from the hub',
    'qbittorrent' => 'Search plugins',
    _ => '',
  };
}

class ServicePluginsScreen extends StatefulWidget {
  final Gateway gw;
  final Map service;
  const ServicePluginsScreen({super.key, required this.gw, required this.service});
  @override
  State<ServicePluginsScreen> createState() => _ServicePluginsScreenState();
}

class _ServicePluginsScreenState extends State<ServicePluginsScreen> {
  Key _k = UniqueKey();
  String _q = '';
  String? _category;
  bool _showCatalog = false;
  final Set<String> _busy = {};

  String get svc => '${widget.service['service']}';
  String get label => '${widget.service['label']}';
  Map get can => (widget.service['can'] as Map?) ?? const {};
  String get base => '/api/v1/plugins/$svc';

  void _reload() => setState(() => _k = UniqueKey());

  Future<void> _do(String what, String id, Future<dynamic> Function() call, {String? done}) async {
    setState(() => _busy.add(id));
    try {
      final r = await call();
      if (mounted) toast(context, done ?? '$id: $what');
      if (r is Map && r['restart_needed'] == true && mounted) toast(context, '$label needs a restart for this');
      _reload();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _installFromCatalog(Map p) async {
    final name = '${p['name']}';
    if (!await confirm(
      context,
      'Install $name?',
      '${p['description'] ?? ''}\n\nIt runs on your server inside $label, and stays installed on every serverforge run.'.trim(),
      'Install',
    )) {
      return;
    }
    await _do('installed', name, () => widget.gw.post('$base/install', {'id': svc == 'jellyfin' ? name : p['id']}), done: '$name installed');
  }

  Future<void> _installOther() async {
    final ctl = TextEditingController();
    final byUrl = can['url_install'] == true;
    final hint = switch (svc) {
      'navidrome' => 'https://…/plugin.ndp',
      'qbittorrent' => 'https://…/engine.py',
      'nextcloud' => 'an app id, e.g. bookmarks',
      'crowdsec' => 'collections/crowdsecurity/nginx',
      _ => 'name',
    };
    final src = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(byUrl ? 'Install from an address' : 'Install'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: byUrl ? TextInputType.url : TextInputType.text,
          decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder()),
          onSubmitted: (t) => Navigator.pop(ctx, t.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: Text(byUrl ? 'Check it' : 'Install')),
        ],
      ),
    );
    if (src == null || src.isEmpty || !mounted) return;
    if (!byUrl) {
      if (!await confirm(context, 'Install $src?', 'It runs on your server inside $label, and stays installed on every serverforge run.', 'Install')) return;
      await _do('installed', src, () => widget.gw.post('$base/install', {'id': src}), done: '$src installed');
      return;
    }
    // look at the file first: who made it, what it may do, which file exactly
    Map info;
    try {
      info = await widget.gw.post('$base/inspect', {'source': src}) as Map;
    } catch (e) {
      if (mounted) toast(context, errText(e));
      return;
    }
    if (!mounted) return;
    final rows = [
      for (final k in ['name', 'version', 'author', 'description', 'website', 'permissions'])
        if (info[k] != null && '${info[k]}'.isNotEmpty) '${k[0].toUpperCase()}${k.substring(1)}: ${info[k]}',
      if (info['sha256'] != null) 'SHA-256: ${info['sha256']}',
      if (info['note'] != null) '${info['note']}',
    ];
    if (!await confirm(context, 'Install ${info['name'] ?? 'this plugin'}?', '${rows.join('\n')}\n\nFrom $src', 'Install')) return;
    await _do(
      'installed',
      src,
      () => widget.gw.post('$base/install', {'source': src, 'sha256': ?info['sha256']}),
      done: '${info['name'] ?? 'Plugin'} installed',
    );
  }

  Future<void> _restart() async {
    if (!await confirm(context, 'Restart $label?', 'It is unavailable for a moment (playback stops).', 'Restart')) return;
    await _do('restarted', '_restart', () => widget.gw.post('$base/restart'), done: '$label restarted');
  }

  void _details(Map p) {
    final id = '${p['id']}';
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              title: Text('${p['name']}', style: Theme.of(context).textTheme.titleMedium),
              subtitle: Text(
                [
                  if (p['version'] != null) 'version ${p['version']}',
                  if (p['category'] != null) '${p['category']}',
                  if (p['kept'] == true) 'kept by serverforge',
                  if (p['custom_config'] == true) 'custom settings',
                ].join(' · '),
              ),
            ),
            if ('${p['description'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text('${p['description']}')),
            if (p['error'] != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text('${p['error']}', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (can['config'] == true && p['has_config'] != false)
              ListTile(
                leading: const Icon(Icons.tune),
                title: const Text('Settings'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PluginSettingsScreen(gw: widget.gw, service: svc, id: id, name: '${p['name']}'),
                    ),
                  );
                },
              ),
            if (p['removable'] != false)
              ListTile(
                leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                title: const Text('Remove'),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (await confirm(context, 'Remove ${p['name']}?', 'It is removed from $label, and serverforge stops installing it.', 'Remove')) {
                    await _do('removed', id, () => widget.gw.post('$base/remove', {'id': id}), done: '${p['name']} removed');
                  }
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(label),
        actions: [
          if (can['restart'] == true) IconButton(icon: const Icon(Icons.restart_alt), tooltip: 'Restart $label', onPressed: _busy.isEmpty ? _restart : null),
        ],
      ),
      floatingActionButton: (can['url_install'] == true || can['catalog'] != true) && !_showCatalog
          ? FloatingActionButton.extended(onPressed: _installOther, icon: const Icon(Icons.add), label: const Text('Install'))
          : null,
      body: Loader<Map>(
        key: _k,
        load: () async => await widget.gw.get('$base${can['catalog'] == true ? '?catalog=1' : ''}') as Map,
        builder: (context, d, reload) {
          final installed = ((d['installed'] as List?) ?? const []).cast<Map>();
          final catalog = ((d['catalog'] as List?) ?? const []).cast<Map>().where((p) => p['installed'] != true).toList();
          final rows = _showCatalog ? catalog : installed;
          final categories = {
            for (final p in rows)
              if (p['category'] != null) '${p['category']}',
          }.toList()..sort();
          final q = _q.toLowerCase();
          final shown = rows
              .where((p) => _category == null || p['category'] == _category)
              .where((p) => q.isEmpty || '${p['name']} ${p['description'] ?? ''} ${p['id']}'.toLowerCase().contains(q))
              .toList();

          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              if (d['restart_needed'] == true)
                Card.filled(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  color: cs.tertiaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.restart_alt),
                    title: Text('Restart $label to finish'),
                    trailing: FilledButton.tonal(onPressed: _busy.isEmpty ? _restart : null, child: const Text('Restart')),
                  ),
                ),
              if (can['catalog'] == true)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: false, label: Text('Installed (${installed.length})')),
                      ButtonSegment(value: true, label: Text('Available (${catalog.length})')),
                    ],
                    selected: {_showCatalog},
                    onSelectionChanged: (v) => setState(() {
                      _showCatalog = v.first;
                      _category = v.first && svc == 'crowdsec' ? 'collections' : null; // the hub's useful entry point
                    }),
                  ),
                ),
              if (rows.length > 8)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: SearchBar(hintText: 'Filter', leading: const Icon(Icons.search), onChanged: (v) => setState(() => _q = v)),
                ),
              if (categories.length > 1)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Row(
                    children: [
                      for (final c in [null, ...categories])
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: FilterChip(label: Text(c ?? 'All'), selected: _category == c, onSelected: (_) => setState(() => _category = c)),
                        ),
                    ],
                  ),
                ),
              if (d['note'] != null && !_showCatalog)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text('${d['note']}', style: TextStyle(color: cs.onSurfaceVariant)),
                ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    rows.isEmpty ? (_showCatalog ? 'Everything in the catalog is installed.' : 'No plugins installed yet.') : 'Nothing matches.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final p in shown.take(300))
                ListTile(
                  title: Text('${p['name']}'),
                  subtitle: Text(
                    [
                      if ('${p['version'] ?? ''}'.isNotEmpty) '${p['version']}',
                      if (_showCatalog && '${p['description'] ?? ''}'.isNotEmpty) '${p['description']}',
                      if (!_showCatalog && p['kept'] == true) 'kept',
                      if (!_showCatalog && p['custom_config'] == true) 'custom settings',
                      if (p['error'] != null) 'error: ${p['error']}',
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: _busy.contains('${_showCatalog && svc == 'jellyfin' ? p['name'] : p['id']}')
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                      : _showCatalog
                      ? FilledButton.tonal(onPressed: () => _installFromCatalog(p), child: const Text('Install'))
                      : can['enable'] == true
                      ? Switch(
                          value: p['enabled'] == true,
                          onChanged: (on) => _do(
                            on ? 'on' : 'off',
                            '${p['id']}',
                            () => widget.gw.post('$base/enable', {'id': p['id'], 'enabled': on}),
                            done: '${p['name']}: ${on ? 'on' : 'off'}',
                          ),
                        )
                      : null,
                  onTap: _showCatalog ? null : () => _details(p),
                ),
              if (shown.length > 300) const Padding(padding: EdgeInsets.all(16), child: Text('Showing 300: filter to find more.')),
            ],
          );
        },
      ),
    );
  }
}

/// A plugin's settings: simple values as fields, anything else as JSON. Saved changes are kept for every run.
class PluginSettingsScreen extends StatefulWidget {
  final Gateway gw;
  final String service, id, name;
  const PluginSettingsScreen({super.key, required this.gw, required this.service, required this.id, required this.name});
  @override
  State<PluginSettingsScreen> createState() => _PluginSettingsScreenState();
}

class _PluginSettingsScreenState extends State<PluginSettingsScreen> {
  Map<String, dynamic>? _orig;
  final Map<String, dynamic> _edit = {};
  Map? _info;
  String? _error;
  bool _json = false, _saving = false;
  final _jsonCtl = TextEditingController();
  final _hostsCtl = TextEditingController();

  bool get nd => widget.service == 'navidrome';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.gw.get('/api/v1/plugins/${widget.service}/config?id=${Uri.encodeQueryComponent(widget.id)}') as Map;
      final cfg = r['config'];
      Map<String, dynamic> settings;
      if (nd && cfg is Map) {
        _info = cfg; // name, version, permissions... and its "config"
        final c = cfg['config'];
        settings = c is Map ? Map<String, dynamic>.from(c) : {};
        _hostsCtl.text = '${cfg['allowed_hosts'] ?? ''}';
      } else {
        settings = cfg is Map ? Map<String, dynamic>.from(cfg) : {};
      }
      setState(() {
        _orig = settings;
        _json = settings.values.any((v) => v is Map || v is List) || settings.isEmpty;
        _jsonCtl.text = const JsonEncoder.withIndent('  ').convert(settings);
      });
    } catch (e) {
      setState(() => _error = errText(e));
    }
  }

  Map<String, dynamic>? _changes() {
    final o = _orig!;
    if (_json) {
      final Object? v;
      try {
        v = jsonDecode(_jsonCtl.text);
      } on FormatException {
        return null;
      }
      if (v is! Map) return null;
      return {
        for (final e in v.entries)
          if (jsonEncode(o[e.key]) != jsonEncode(e.value)) '${e.key}': e.value,
      };
    }
    return {
      for (final e in _edit.entries)
        if (jsonEncode(o[e.key]) != jsonEncode(e.value)) e.key: e.value,
    };
  }

  Future<void> _save() async {
    final ch = _changes();
    if (ch == null) {
      toast(context, 'That is not a JSON object');
      return;
    }
    final hosts = _hostsCtl.text.trim();
    final hostsChanged = nd && hosts != '${_info?['allowed_hosts'] ?? ''}';
    if (ch.isEmpty && !hostsChanged) {
      Navigator.pop(context);
      return;
    }
    final settings = nd
        ? {
            if (ch.isNotEmpty) 'config': {...?_orig, ...ch},
            if (hostsChanged) 'allowed_hosts': hosts,
          }
        : ch;
    setState(() => _saving = true);
    try {
      await widget.gw.post('/api/v1/plugins/${widget.service}/config', {'id': widget.id, 'settings': settings});
      if (mounted) {
        toast(context, '${widget.name}: settings saved');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String k, dynamic v) {
    final cur = _edit.containsKey(k) ? _edit[k] : v;
    if (v is bool) {
      return SwitchListTile(title: Text(k), value: cur == true, onChanged: (b) => setState(() => _edit[k] = b));
    }
    final secret = isSecretKey(k);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: TextFormField(
        initialValue: v == null ? '' : '$v',
        obscureText: secret,
        keyboardType: v is num ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: k, border: const OutlineInputBorder()),
        onChanged: (t) => _edit[k] = v is int ? (int.tryParse(t) ?? t) : (v is double ? (double.tryParse(t) ?? t) : t),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = _orig;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        actions: [
          if (o != null)
            IconButton(
              tooltip: _json ? 'Edit as fields' : 'Edit as JSON',
              icon: Icon(_json ? Icons.list_alt : Icons.data_object),
              onPressed: o.values.any((v) => v is Map || v is List)
                  ? null
                  : () => setState(() {
                      if (!_json) _jsonCtl.text = const JsonEncoder.withIndent('  ').convert({...o, ..._edit});
                      _json = !_json;
                    }),
            ),
        ],
      ),
      floatingActionButton: o == null
          ? null
          : FloatingActionButton.extended(onPressed: _saving ? null : _save, icon: const Icon(Icons.save_outlined), label: const Text('Save')),
      body: _error != null
          ? EmptyState(icon: Icons.error_outline, text: _error!)
          : o == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(top: 8, bottom: 96),
              children: [
                if (nd && _info != null) ...[
                  ListTile(dense: true, title: const Text('Permissions'), subtitle: Text('${_info!['permissions'] ?? 'none'}')),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: TextField(
                      controller: _hostsCtl,
                      decoration: const InputDecoration(
                        labelText: 'Allowed hosts',
                        helperText: 'Comma-separated; empty blocks network access',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const Divider(),
                ],
                if (_json)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      controller: _jsonCtl,
                      maxLines: null,
                      minLines: 8,
                      style: mono,
                      decoration: const InputDecoration(border: OutlineInputBorder(), helperText: 'Only the keys you change are saved'),
                    ),
                  )
                else
                  for (final e in o.entries) _field(e.key, e.value),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text('Saved settings are kept on the server and set again by every serverforge run.'),
                ),
              ],
            ),
    );
  }
}
