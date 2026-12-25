import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'server.dart' show PlanScreen;

/// The icons an add-on's addon.json may name (anything else shows a puzzle piece).
const _icons = <String, IconData>{
  'extension': Icons.extension_rounded,
  'sports_esports': Icons.sports_esports_rounded,
  'play_arrow': Icons.play_arrow_rounded,
  'stop': Icons.stop_rounded,
  'restart_alt': Icons.restart_alt_rounded,
  'refresh': Icons.refresh_rounded,
  'backup': Icons.backup_rounded,
  'restore': Icons.restore_rounded,
  'chat': Icons.chat_rounded,
  'person_add': Icons.person_add_rounded,
  'person_remove': Icons.person_remove_rounded,
  'terminal': Icons.terminal_rounded,
  'settings': Icons.settings_rounded,
  'download': Icons.download_rounded,
  'upload': Icons.upload_rounded,
  'delete': Icons.delete_outline_rounded,
  'bolt': Icons.bolt_rounded,
  'cloud': Icons.cloud_rounded,
  'storage': Icons.storage_rounded,
  'dns': Icons.dns_rounded,
  'public': Icons.public_rounded,
  'lock': Icons.lock_rounded,
  'key': Icons.key_rounded,
  'music_note': Icons.music_note_rounded,
  'movie': Icons.movie_rounded,
  'photo': Icons.photo_rounded,
  'home': Icons.home_rounded,
  'lightbulb': Icons.lightbulb_rounded,
  'thermostat': Icons.thermostat_rounded,
  'videocam': Icons.videocam_rounded,
  'smart_toy': Icons.smart_toy_rounded,
  'code': Icons.code_rounded,
  'build': Icons.build_rounded,
  'send': Icons.send_rounded,
  'save': Icons.save_rounded,
  'speed': Icons.speed_rounded,
  'groups': Icons.groups_rounded,
  'shield': Icons.shield_rounded,
};

IconData addonIcon(Object? name) => _icons['$name'] ?? Icons.extension_rounded;

Color addonColor(Object? hex) {
  final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch('${hex ?? ''}');
  return m == null ? Forge.ember : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}

Color stateColor(String s) => switch (s) {
  'running' || 'ok' || 'up' => Forge.ok,
  'starting' || 'busy' || 'updating' => const Color(0xFFF59E0B),
  'error' || 'failed' || 'down' => Forge.bad,
  _ => const Color(0xFF8B8494),
};

/// A tile for an add-on, the size of the web apps' tiles (the Apps tab).
class AddonTile extends StatelessWidget {
  final Gateway gw;
  final Map addon;
  final VoidCallback? onBack;
  const AddonTile({super.key, required this.gw, required this.addon, this.onBack});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AddonScreen(gw: gw, name: '${addon['name']}'),
            ),
          );
          onBack?.call();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Bubble(addonIcon(addon['icon']), addonColor(addon['color']), size: 52),
              const SizedBox(height: 10),
              Text(
                '${addon['title']}',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Every add-on on the server: the ones it runs, and the ones it could.
class AddonsScreen extends StatelessWidget {
  final Gateway gw;
  const AddonsScreen({super.key, required this.gw});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add-ons')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _addFromGit(context),
      icon: const Icon(Icons.add_rounded),
      label: const Text('Add from Git'),
    ),
    body: Loader<List>(
      load: () async => await gw.get('/api/v1/addons') as List,
      builder: (context, list, reload) {
        if (list.isEmpty) {
          return const EmptyState(
            icon: Icons.extension_rounded,
            text: 'No add-ons on this server. An add-on is a folder in /etc/serverforge/addons with its module, its panel and its actions.',
          );
        }
        final on = list.where((a) => (a as Map)['installed'] == true).toList(), off = list.where((a) => (a as Map)['installed'] != true).toList();
        Widget tile(Map a) => NavTile(
          icon: addonIcon(a['icon']),
          color: addonColor(a['color']),
          title: '${a['title']}',
          subtitle: '${a['description']}'.isEmpty ? null : '${a['description']}',
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AddonScreen(gw: gw, name: '${a['name']}'),
              ),
            );
            reload();
          },
        );
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              if (on.isNotEmpty) Section('Running here', [for (final a in on) tile(a as Map)]),
              if (off.isNotEmpty) Section('Available', [for (final a in off) tile(a as Map)]),
            ],
          ),
        );
      },
    ),
  );

  Future<void> _addFromGit(BuildContext context) async {
    final url = TextEditingController(), ref = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add an add-on from Git'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: url,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'Repository', hintText: 'https://github.com/someone/my-addon'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ref,
              decoration: const InputDecoration(labelText: 'Branch or tag (optional)'),
            ),
            const SizedBox(height: 12),
            const Text('You see every file before anything is installed.'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Look at it')),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    final name = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => AddonPreviewScreen(gw: gw, url: url.text.trim(), ref: ref.text.trim()),
      ),
    );
    if (name != null && context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AddonScreen(gw: gw, name: name),
        ),
      );
    }
  }
}

/// One add-on's panel, drawn from its addon.json: tabs of blocks (its status, groups of buttons, lists
/// with what can be done to each item, a console, its settings in serverforge's config).
class AddonScreen extends StatefulWidget {
  final Gateway gw;
  final String name;
  const AddonScreen({super.key, required this.gw, required this.name});
  @override
  State<AddonScreen> createState() => _AddonScreenState();
}

class _AddonScreenState extends State<AddonScreen> {
  Map? _d;
  String? _error, _busy;
  final _changed = ValueNotifier<int>(0); // the lists reload when an action ran
  Timer? _timer;

  Map get _panel => (_d?['panel'] as Map?) ?? {};
  String get _state => '${(_d?['status'] as Map?)?['state'] ?? (_d?['installed'] == true ? 'unknown' : 'not set up')}';
  Color get _color => addonColor(_d?['color']);

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _changed.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    try {
      final d = await widget.gw.get('/api/v1/addons/${widget.name}') as Map;
      if (mounted) setState(() => (_d = d, _error = null));
    } catch (e) {
      if (mounted && !quiet) setState(() => _error = errText(e));
    }
  }

  Future<void> _uninstall() async {
    final ok = await confirm(context, 'Remove ${_d?['title']}?', 'Its folder goes (a copy is kept in the server\'s backups).', 'Remove');
    if (ok != true) return;
    try {
      await widget.gw.post('/api/v1/addons/${widget.name}/uninstall', {});
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Map? _spec(String id) => (_panel['actions'] as List? ?? []).cast<Map>().where((a) => a['id'] == id).firstOrNull;
  bool _fits(Map a) => a['when'] is! List || (a['when'] as List).contains(_state);

  /// Runs an action: asks for its input (or uses [item]), confirms when it says so; the answer as a message
  /// (or a page, when long). Returns the output, or null when it did not run.
  Future<Object?> run(String id, {String? item, bool quiet = false}) async {
    final a = _spec(id);
    if (a == null) return null;
    final label = '${a['label'] ?? id}';
    String? input = item;
    final want = a['input'];
    if (input == null && want is Map) {
      input = want['type'] == 'choice' ? await _choose(label, want) : await _ask(label, want);
      if (input == null) return null;
    }
    if (a['confirm'] != null && mounted) {
      final ok = await confirm(context, item == null ? '$label?' : '$label: $item?', '${a['confirm']}', label);
      if (ok != true) return null;
    }
    setState(() => _busy = id);
    try {
      final r = await widget.gw.post('/api/v1/addons/${widget.name}/actions/$id', {'input': ?input}) as Map;
      final out = r['output'];
      final text = (out is String ? out : '').trim();
      if (mounted && !quiet) {
        if (text.contains('\n') || text.length > 140) {
          _showText(label, text);
        } else {
          toast(context, text.isEmpty ? '$label: done' : text);
        }
      }
      return out;
    } catch (e) {
      if (mounted) toast(context, errText(e));
      return null;
    } finally {
      if (mounted) setState(() => _busy = null);
      _changed.value++;
      Future<void>.delayed(const Duration(milliseconds: 700), () => _load(quiet: true));
    }
  }

  /// Saves a file a list offers on the phone (the system's save dialog), streamed from the gateway.
  Future<void> download(String act, String item) async {
    try {
      await widget.gw.get('/api/v1/addons/${widget.name}'); // a fresh token
      final gw = widget.gw;
      final uri = Uri.parse('${gw.kf.serverUrl}/api/v1/addons/${widget.name}/download/$act').replace(queryParameters: {'item': item});
      final req = await gw.client.getUrl(uri);
      req.headers.set('Authorization', 'Bearer ${gw.access}');
      final res = await req.close();
      if (res.statusCode != 200) {
        await res.drain<void>();
        throw ApiError(res.statusCode, 'The server did not send it (${res.statusCode})');
      }
      final data = res.map((c) => c is Uint8List ? c : Uint8List.fromList(c));
      final Uri? saved;
      if (FilePicker.supportsSaveFileFromStream) {
        saved = await FilePicker.saveFileFromStream(fileName: item, data: data);
      } else {
        final b = BytesBuilder(copy: false);
        await for (final c in data) {
          b.add(c);
        }
        saved = await FilePicker.saveFile(fileName: item, bytes: b.takeBytes());
      }
      if (mounted && saved != null) toast(context, '$item saved');
    } on SocketException catch (e) {
      if (mounted) toast(context, 'Download failed: ${e.message}');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  /// A read-only action (a list's source, the log): its output, no messages.
  Future<Object?> read(String id) async => ((await widget.gw.post('/api/v1/addons/${widget.name}/actions/$id', {})) as Map)['output'];

  Future<String?> _ask(String title, Map want) async {
    final c = TextEditingController();
    final re = RegExp('${want['pattern'] ?? r'^.{1,200}$'}');
    String? err;
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          void send() => re.hasMatch(c.text) ? Navigator.pop(ctx, c.text) : set(() => err = 'Not accepted here');
          return AlertDialog(
            title: Text(title),
            content: TextField(
              controller: c,
              autofocus: true,
              decoration: InputDecoration(labelText: '${want['label'] ?? 'Input'}', errorText: err),
              onSubmitted: (_) => send(),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(onPressed: send, child: const Text('Send')),
            ],
          );
        },
      ),
    );
  }

  Future<String?> _choose(String title, Map want) => showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('${want['label'] ?? title}', style: Theme.of(ctx).textTheme.titleMedium),
          ),
          for (final o in (want['options'] as List? ?? []))
            ListTile(title: Text('${o is Map ? (o['label'] ?? o['value']) : o}'), onTap: () => Navigator.pop(ctx, '${o is Map ? o['value'] : o}')),
        ],
      ),
    ),
  );

  void _showText(String title, String text) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => _TextScreen(title: title, text: text),
    ),
  );

  /// The tabs: addon.json's, or (for a simple add-on) one with its status, all its buttons and its log.
  List<Map> get _tabs {
    final t = (_panel['tabs'] as List? ?? []).cast<Map>();
    if (t.isNotEmpty) return t;
    return [
      {
        'title': 'Overview',
        'blocks': [
          {'type': 'status'},
          {
            'type': 'actions',
            'actions': [for (final a in (_panel['actions'] as List? ?? []).cast<Map>()) a['id']],
          },
          if (_panel['logs'] != null) {'type': 'log', 'source': _panel['logs']},
        ],
      },
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (_error != null || d == null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.name)),
        body: _error != null
            ? EmptyState(
                icon: Icons.extension_off_rounded,
                text: _error!,
                action: FilledButton(onPressed: _load, child: const Text('Try again')),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }
    if (d['installed'] != true) {
      final settings = [
        for (final t in _tabs)
          for (final b in (t['blocks'] as List? ?? []).cast<Map>())
            if (b['type'] == 'settings') b,
      ];
      return Scaffold(
        appBar: AppBar(
          title: Text('${d['title']}'),
          actions: [
            if (d['own'] == true)
              PopupMenuButton<String>(
                onSelected: (_) => _uninstall(),
                itemBuilder: (_) => [const PopupMenuItem(value: 'remove', child: Text('Remove this add-on'))],
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _StatusCard(d: d, state: _state, color: _color),
            const SizedBox(height: 16),
            if (d['source'] is Map)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'From ${(d['source'] as Map)['url']} (commit ${'${(d['source'] as Map)['commit']}'.padRight(12).substring(0, 12)})',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                ),
              ),
            _SettingsBlock(
              host: this,
              block: settings.isEmpty
                  ? {'settings': []}
                  : {
                      'settings': [for (final b in settings) ...(b['settings'] as List? ?? [])],
                      'note': 'Not set up yet. Choose its settings, then turn it on: you review what serverforge would do first.',
                    },
              turnOn: true,
            ),
          ],
        ),
      );
    }
    final tabs = _tabs;
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${d['title']}'),
          actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: () => (_load(), _changed.value++))],
          bottom: tabs.length < 2
              ? null
              : TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    for (final t in tabs)
                      Tab(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (t['icon'] != null) ...[Icon(addonIcon(t['icon']), size: 18), const SizedBox(width: 6)],
                            Text('${t['title']}'),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        body: TabBarView(children: [for (final t in tabs) _tab(t)]),
      ),
    );
  }

  Widget _tab(Map t) {
    final blocks = (t['blocks'] as List? ?? []).cast<Map>();
    final console = blocks.where((b) => b['type'] == 'console').firstOrNull;
    if (console != null) return _ConsoleBlock(host: this, block: console);
    return RefreshIndicator(
      onRefresh: () async {
        _changed.value++;
        await _load();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [for (final b in blocks) Padding(padding: const EdgeInsets.only(bottom: 14), child: _block(b))],
      ),
    );
  }

  Widget _block(Map b) => switch ('${b['type']}') {
    'status' => _StatusCard(d: _d!, state: _state, color: _color),
    'actions' => _actions(b),
    'list' => _ListBlock(key: ValueKey('list-${b['source']}'), host: this, block: b),
    'log' => Card(
      clipBehavior: Clip.antiAlias,
      child: NavTile(
        icon: Icons.receipt_long_rounded,
        color: const Color(0xFF64748B),
        title: 'Log',
        subtitle: 'What it printed lately',
        onTap: () async => _showText('${_d?['title']}: log', '${await read('${b['source']}') ?? ''}'),
      ),
    ),
    'settings' => _SettingsBlock(host: this, block: b),
    _ => const SizedBox.shrink(),
  };

  Widget _actions(Map b) {
    final acts = [for (final id in (b['actions'] as List? ?? [])) ?_spec('$id')].where(_fits).toList();
    if (acts.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (b['title'] != null) _BlockTitle('${b['title']}'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final a in acts)
              _ActionChip(
                icon: addonIcon(a['icon']),
                label: '${a['label'] ?? a['id']}',
                color: _color,
                busy: _busy == a['id'],
                onTap: _busy == null ? () => run('${a['id']}') : null,
              ),
          ],
        ),
      ],
    );
  }
}

class _BlockTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const _BlockTitle(this.text, {this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 0, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class _StatusCard extends StatelessWidget {
  final Map d;
  final String state;
  final Color color;
  const _StatusCard({required this.d, required this.state, required this.color});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final st = d['status'] as Map?;
    final facts = (st?['facts'] as List? ?? []).cast<Map>();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(colors: [color.withValues(alpha: 0.28), cs.surfaceContainer], begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Bubble(addonIcon(d['icon']), color, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: stateColor(state),
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: stateColor(state).withValues(alpha: 0.8), blurRadius: 8)],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          state.toUpperCase(),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('${st?['summary'] ?? d['description'] ?? ''}', style: Forge.head(20, weight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (final f in facts)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text('${f['label']}', style: TextStyle(color: cs.onSurfaceVariant)),
                    ),
                    Expanded(
                      child: SelectableText('${f['value']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// A list from a source action ({items: [{id, title, subtitle, state}], note, empty}), with what can be
/// done to each item (a menu, or a switch for on/off items) and an add button.
class _ListBlock extends StatefulWidget {
  final _AddonScreenState host;
  final Map block;
  const _ListBlock({super.key, required this.host, required this.block});
  @override
  State<_ListBlock> createState() => _ListBlockState();
}

class _ListBlockState extends State<_ListBlock> {
  Map? _data;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    widget.host._changed.addListener(_load);
    final every = widget.block['refresh'];
    if (every is num && every >= 5) _timer = Timer.periodic(Duration(seconds: every.toInt()), (_) => _load());
  }

  @override
  void dispose() {
    widget.host._changed.removeListener(_load);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final out = await widget.host.read('${widget.block['source']}');
      if (mounted) setState(() => (_data = out is Map ? out : {'items': []}, _error = null));
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.block, h = widget.host;
    final cs = Theme.of(context).colorScheme;
    final items = (_data?['items'] as List? ?? []).cast<Map>();
    final add = b['add'] == null ? null : h._spec('${b['add']}');
    final toggle = b['toggle'] as Map?;
    final itemActs = [for (final id in (b['item_actions'] as List? ?? [])) ?h._spec('$id')];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _BlockTitle(
          '${b['title'] ?? ''}',
          trailing: add != null && h._fits(add)
              ? TextButton.icon(onPressed: () => h.run('${add['id']}'), icon: const Icon(Icons.add_rounded, size: 18), label: Text('${add['label']}'))
              : null,
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: _data == null && _error == null
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_error != null)
                      ListTile(
                        leading: Icon(Icons.error_outline_rounded, color: cs.error),
                        title: Text(_error!),
                      ),
                    if (_error == null && items.isEmpty)
                      ListTile(
                        title: Text('${_data?['empty'] ?? 'Nothing here.'}', style: TextStyle(color: cs.onSurfaceVariant)),
                      ),
                    for (final it in items)
                      ListTile(
                        title: Text('${it['title'] ?? it['id']}'),
                        subtitle: it['subtitle'] == null ? null : Text('${it['subtitle']}'),
                        trailing: toggle != null && const {'true', 'false'}.contains('${it['state']}')
                            ? Switch(
                                value: '${it['state']}' == '${toggle['state_on'] ?? 'true'}',
                                onChanged: h._busy != null ? null : (on) => h.run('${on ? toggle['on'] : toggle['off']}', item: '${it['id']}', quiet: true),
                              )
                            : itemActs.where(h._fits).isEmpty && b['download'] == null
                            ? null
                            : PopupMenuButton<String>(
                                onSelected: (id) => id == '_download' ? h.download('${b['download']}', '${it['id']}') : h.run(id, item: '${it['id']}'),
                                itemBuilder: (_) => [
                                  if (b['download'] != null)
                                    const PopupMenuItem(
                                      value: '_download',
                                      child: Row(children: [Icon(Icons.download_rounded, size: 20), SizedBox(width: 12), Text('Download to this phone')]),
                                    ),
                                  for (final a in itemActs.where(h._fits))
                                    PopupMenuItem(
                                      value: '${a['id']}',
                                      child: Row(children: [Icon(addonIcon(a['icon']), size: 20), const SizedBox(width: 12), Text('${a['label']}')]),
                                    ),
                                ],
                              ),
                      ),
                    if (_data?['note'] != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                        child: Text('${_data!['note']}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// The console: the log, refreshed every few seconds, and a line to run commands.
class _ConsoleBlock extends StatefulWidget {
  final _AddonScreenState host;
  final Map block;
  const _ConsoleBlock({required this.host, required this.block});
  @override
  State<_ConsoleBlock> createState() => _ConsoleBlockState();
}

class _ConsoleBlockState extends State<_ConsoleBlock> {
  final _c = TextEditingController();
  final _scroll = ScrollController();
  String _log = '';
  final List<String> _mine = []; // commands sent from here, with their answers
  Timer? _timer;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final src = widget.block['log'];
    if (src == null) return;
    try {
      final out = await widget.host.read('$src');
      if (!mounted || out is! String || out == _log) return;
      final atEnd = !_scroll.hasClients || _scroll.position.pixels >= _scroll.position.maxScrollExtent - 40;
      setState(() => _log = out);
      if (atEnd) WidgetsBinding.instance.addPostFrameCallback((_) => _scroll.hasClients ? _scroll.jumpTo(_scroll.position.maxScrollExtent) : null);
    } catch (_) {}
  }

  Future<void> _send() async {
    final cmd = _c.text.trim().replaceFirst(RegExp(r'^/'), '');
    if (cmd.isEmpty) return;
    setState(() => _sending = true);
    final out = await widget.host.run('${widget.block['action']}', item: cmd, quiet: true);
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (out != null) {
        _mine.add('> $cmd\n${'$out'.trim()}');
        _c.clear();
      }
    });
    _load();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Container(
          color: const Color(0xFF0E0C10),
          width: double.infinity,
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              [_log.trimRight(), ..._mine].where((s) => s.isNotEmpty).join('\n'),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.35, color: Color(0xFFE8E2EA)),
            ),
          ),
        ),
      ),
      if (widget.block['action'] != null)
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _c,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(hintText: 'A command, e.g. list or give alice diamond 3', prefixIcon: Icon(Icons.chevron_right_rounded)),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// The add-on's settings in serverforge's config: edited here, reviewed (a dry run) and applied like any change.
class _SettingsBlock extends StatefulWidget {
  final _AddonScreenState host;
  final Map block;
  final bool turnOn; // not set up yet: the button adds it to MODULES too
  const _SettingsBlock({required this.host, required this.block, this.turnOn = false});
  @override
  State<_SettingsBlock> createState() => _SettingsBlockState();
}

class _SettingsBlockState extends State<_SettingsBlock> {
  Map<String, String>? _now;
  final Map<String, String> _changes = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await widget.host.widget.gw.get('/api/v1/config') as Map;
      final all = {for (final s in ((d['settings'] as List?) ?? []).cast<Map>()) '${s['key']}': '${s['value']}'};
      if (mounted) setState(() => (_now = all, _error = null));
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  String _value(Map s) => _changes['${s['key']}'] ?? _now?['${s['key']}'] ?? '${s['default'] ?? ''}';

  void _set(Map s, String v) => setState(() {
    final k = '${s['key']}', was = _now?[k] ?? '${s['default'] ?? ''}';
    v == was ? _changes.remove(k) : _changes[k] = v;
  });

  Future<void> _editText(Map s) async {
    final c = TextEditingController(text: _value(s));
    final re = RegExp('${s['pattern'] ?? r'^.{0,200}$'}');
    String? err;
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          void save() => re.hasMatch(c.text) ? Navigator.pop(ctx, c.text) : set(() => err = 'Not accepted here');
          return AlertDialog(
            title: Text('${s['label']}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: c,
                  autofocus: true,
                  decoration: InputDecoration(errorText: err),
                  onSubmitted: (_) => save(),
                ),
                if (s['help'] != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${s['help']}')),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(onPressed: save, child: const Text('OK')),
            ],
          );
        },
      ),
    );
    if (v != null) _set(s, v);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final settings = (widget.block['settings'] as List? ?? []).cast<Map>();
    if (_error != null) return Card(child: ListTile(title: Text(_error!)));
    if (_now == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.block['note'] != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text('${widget.block['note']}', style: TextStyle(color: cs.onSurfaceVariant)),
          ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: [for (final s in settings) _row(s, cs)]),
        ),
        const SizedBox(height: 16),
        if (_changes.isNotEmpty || widget.turnOn)
          GlowButton(
            onPressed: () async {
              final name = widget.host.widget.name;
              final changes = Map.of(_changes);
              if (widget.turnOn) {
                final mods = (_now?['MODULES'] ?? '').split(',').map((m) => m.trim()).where((m) => m.isNotEmpty).toList();
                if (!mods.contains(name)) changes['MODULES'] = [...mods, name].join(',');
              }
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PlanScreen(gw: widget.host.widget.gw, changes: changes, modules: [name]),
                ),
              );
              _changes.clear();
              await _load();
              widget.host._load(quiet: true);
            },
            child: Text(widget.turnOn ? 'Turn on ${widget.host._d?['title'] ?? widget.host.widget.name}' : 'Review ${plural(_changes.length, 'change')}'),
          ),
      ],
    );
  }

  Widget _row(Map s, ColorScheme cs) {
    final v = _value(s);
    final changed = _changes.containsKey('${s['key']}');
    final label = Text(
      '${s['label']}',
      style: changed ? TextStyle(color: cs.primary, fontWeight: FontWeight.w700) : null,
    );
    final help = s['help'] == null ? null : Text('${s['help']}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5));
    switch ('${s['type']}') {
      case 'toggle':
        return SwitchListTile(title: label, subtitle: help, value: v == 'yes', onChanged: (on) => _set(s, on ? 'yes' : 'no'));
      case 'choice':
        final opts = [for (final o in (s['options'] as List? ?? [])) '$o'];
        return ListTile(
          title: label,
          subtitle: help,
          trailing: DropdownButton<String>(
            value: opts.contains(v) ? v : null,
            hint: Text(v),
            underline: const SizedBox.shrink(),
            items: [for (final o in opts) DropdownMenuItem(value: o, child: Text(o))],
            onChanged: (o) => o == null ? null : _set(s, o),
          ),
        );
      case 'number':
        final n = int.tryParse(v) ?? 0, lo = (s['min'] as num?)?.toInt() ?? 0, hi = (s['max'] as num?)?.toInt() ?? 1000;
        return ListTile(
          title: label,
          subtitle: help,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(icon: const Icon(Icons.remove_rounded), onPressed: n > lo ? () => _set(s, '${n - 1}') : null),
              SizedBox(
                width: 34,
                child: Text(
                  '$n',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(icon: const Icon(Icons.add_rounded), onPressed: n < hi ? () => _set(s, '${n + 1}') : null),
            ],
          ),
        );
      default:
        return ListTile(
          title: label,
          subtitle: Text(v.isEmpty ? '(empty)' : v, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.edit_rounded, size: 20),
          onTap: () => _editText(s),
        );
    }
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool busy;
  final VoidCallback? onTap;
  const _ActionChip({required this.icon, required this.label, required this.color, required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              busy ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: color)) : Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TextScreen extends StatelessWidget {
  final String title, text;
  const _TextScreen({required this.title, required this.text});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SingleChildScrollView(
      reverse: true,
      padding: const EdgeInsets.all(14),
      child: SelectableText(text.isEmpty ? '(nothing)' : text, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 1.35)),
    ),
  );
}

/// What an add-on from Git would install: where from, which commit, and every file to read. Installing
/// needs this preview (the gateway installs exactly these files) and a yes.
class AddonPreviewScreen extends StatefulWidget {
  final Gateway gw;
  final String url, ref;
  const AddonPreviewScreen({super.key, required this.gw, required this.url, required this.ref});
  @override
  State<AddonPreviewScreen> createState() => _AddonPreviewScreenState();
}

class _AddonPreviewScreenState extends State<AddonPreviewScreen> {
  Map? _p;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.gw
        .post('/api/v1/addons/preview', {'url': widget.url, if (widget.ref.isNotEmpty) 'ref': widget.ref})
        .then((r) => mounted ? setState(() => _p = r as Map) : null)
        .catchError((Object e) => mounted ? setState(() => _error = errText(e)) : null);
  }

  Future<void> _install() async {
    final p = _p!;
    final ok = await confirm(
      context,
      'Install ${p['title']}?',
      'Its module and actions run as root on your server. Install it only if you trust where it comes from and read what it does.\n\n'
          '${p['url']}\ncommit ${'${p['commit']}'.substring(0, 12)}',
      'Install',
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await widget.gw.post('/api/v1/addons/install', {'token': p['token']});
      if (mounted) Navigator.pop(context, '${p['name']}');
    } catch (e) {
      if (mounted) {
        toast(context, errText(e));
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = _p;
    return Scaffold(
      appBar: AppBar(title: const Text('Before you install')),
      body: _error != null
          ? EmptyState(icon: Icons.cloud_off_rounded, text: _error!)
          : p == null
          ? const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(height: 14), Text('Fetching it…')]),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                Row(
                  children: [
                    Bubble(addonIcon(p['icon']), addonColor(p['color']), size: 56),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${p['title']}', style: Forge.head(22, weight: FontWeight.w700)),
                          Text(
                            '${p['name']}${'${p['version']}'.isNotEmpty ? ' · ${p['version']}' : ''}${p['replaces'] == true ? ' · replaces the one installed' : ''}',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if ('${p['description']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('${p['description']}')),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Forge.bad.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: Forge.bad),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'This is code from outside. Once it is set up, its module and its buttons run as root on your server. '
                          'Read module.sh and the actions below.',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Section('Where from', [
                  ListTile(dense: true, title: const Text('Repository'), subtitle: SelectableText('${p['url']}')),
                  ListTile(
                    dense: true,
                    title: const Text('Commit'),
                    subtitle: SelectableText('${p['commit']}', style: mono),
                  ),
                ]),
                Section('${(p['files'] as List).length} files', [
                  for (final f in (p['files'] as List).cast<Map>())
                    ExpansionTile(
                      shape: const Border(),
                      initiallyExpanded: f['path'] == 'module.sh',
                      leading: Icon(f['executable'] == true ? Icons.terminal_rounded : Icons.description_outlined, size: 20),
                      title: Text('${f['path']}', style: mono.copyWith(fontSize: 13)),
                      subtitle: Text('${f['size']} bytes${f['executable'] == true ? ' · runs' : ''}'),
                      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: const Color(0xFF0E0C10), borderRadius: BorderRadius.circular(12)),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SelectableText(
                              f['text'] == null ? '(not text, or too big to show)' : '${f['text']}',
                              style: mono.copyWith(fontSize: 11.5, color: const Color(0xFFE8E2EA), height: 1.35),
                            ),
                          ),
                        ),
                      ],
                    ),
                ]),
                const SizedBox(height: 8),
                GlowButton(onPressed: _busy ? null : _install, child: Text(_busy ? 'Installing…' : 'Install ${p['title']}')),
                const SizedBox(height: 8),
                Text(
                  'Installing does not start it: you choose its settings and turn it on next.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                ),
              ],
            ),
    );
  }
}
