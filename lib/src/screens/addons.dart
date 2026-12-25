import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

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

/// Every add-on on the server: the ones it runs, and the ones it could.
class AddonsScreen extends StatelessWidget {
  final Gateway gw;
  const AddonsScreen({super.key, required this.gw});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add-ons')),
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
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (on.isNotEmpty) Section('Running here', [for (final a in on) _tile(context, a as Map, reload)]),
              if (off.isNotEmpty) Section('Available', [for (final a in off) _tile(context, a as Map, reload)]),
            ],
          ),
        );
      },
    ),
  );

  Widget _tile(BuildContext context, Map a, Future<void> Function() reload) => NavTile(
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
}

/// One add-on's panel, drawn from its addon.json: its status, the buttons that fit that status, its log.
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await widget.gw.get('/api/v1/addons/${widget.name}') as Map;
      if (mounted) setState(() => (_d = d, _error = null));
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  Future<void> _run(Map a) async {
    final label = '${a['label'] ?? a['id']}';
    String? input;
    final want = a['input'];
    if (want is Map) {
      input = await _ask(label, want);
      if (input == null) return;
    }
    if (a['confirm'] != null && mounted) {
      final ok = await confirm(context, '$label?', '${a['confirm']}', label);
      if (ok != true) return;
    }
    setState(() => _busy = '${a['id']}');
    try {
      final r = await widget.gw.post('/api/v1/addons/${widget.name}/actions/${a['id']}', {'input': ?input}) as Map;
      final out = '${r['output'] ?? ''}'.trim();
      if (mounted) {
        if (out.contains('\n') || out.length > 120) {
          _showText(label, out);
        } else {
          toast(context, out.isEmpty ? '$label: done' : out);
        }
      }
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = null);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      _load();
    }
  }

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

  void _showText(String title, String text) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => _TextScreen(title: title, text: text),
    ),
  );

  Future<void> _logs() async {
    final id = (_d?['panel'] as Map?)?['logs'];
    setState(() => _busy = 'logs');
    try {
      final r = await widget.gw.post('/api/v1/addons/${widget.name}/actions/$id', {}) as Map;
      if (mounted) _showText('${_d?['title']}: log', '${r['output'] ?? ''}');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('${d?['title'] ?? widget.name}'),
        actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _load)],
      ),
      body: _error != null
          ? EmptyState(
              icon: Icons.extension_off_rounded,
              text: _error!,
              action: FilledButton(onPressed: _load, child: const Text('Try again')),
            )
          : d == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(onRefresh: _load, child: _body(context, d, cs)),
    );
  }

  Widget _body(BuildContext context, Map d, ColorScheme cs) {
    final color = addonColor(d['color']);
    final st = d['status'] as Map?;
    final state = '${st?['state'] ?? (d['installed'] == true ? 'unknown' : 'not set up')}';
    final panel = (d['panel'] as Map?) ?? {};
    final actions = [
      for (final a in (panel['actions'] as List? ?? []).cast<Map>())
        if (a['when'] is! List || (a['when'] as List).contains(state)) a,
    ];
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Container(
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
                              style: t.labelMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1.2, color: cs.onSurfaceVariant),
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
              if (st?['facts'] is List && (st!['facts'] as List).isNotEmpty) ...[
                const SizedBox(height: 16),
                for (final f in (st['facts'] as List).cast<Map>())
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
        ),
        const SizedBox(height: 16),
        if (d['installed'] != true)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Text(
                '${d['title']} is not set up on this server yet. In Server, add ${d['name']} to MODULES (and its settings), '
                'then review and apply the change.\n\n${d['description'] ?? ''}',
              ),
            ),
          )
        else ...[
          if (actions.isNotEmpty)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final a in actions)
                  _ActionChip(
                    icon: addonIcon(a['icon']),
                    label: '${a['label'] ?? a['id']}',
                    color: color,
                    busy: _busy == a['id'],
                    onTap: _busy == null ? () => _run(a) : null,
                  ),
              ],
            ),
          if (panel['logs'] != null) ...[
            const SizedBox(height: 16),
            Card(
              clipBehavior: Clip.antiAlias,
              child: NavTile(
                icon: Icons.receipt_long_rounded,
                color: const Color(0xFF64748B),
                title: 'Log',
                subtitle: 'What it printed lately',
                onTap: _busy == null ? _logs : null,
              ),
            ),
          ],
        ],
      ],
    );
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
