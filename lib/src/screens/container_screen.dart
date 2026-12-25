import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';

/// Docker's "2026-12-25T09:32:52.625354222Z text" as "09:32:52 text" (the date is today's, mostly).
String shortTime(String line) {
  final m = RegExp(r'^\d{4}-\d\d-\d\dT(\d\d:\d\d:\d\d)(?:\.\d+)?Z? ').firstMatch(line);
  return m == null ? line : '${m.group(1)} ${line.substring(m.end)}';
}

/// One container: its last log lines (newest at the bottom), and a restart.
class ContainerScreen extends StatefulWidget {
  final Gateway gw;
  final Map container; // name, status, version/image
  const ContainerScreen({super.key, required this.gw, required this.container});
  @override
  State<ContainerScreen> createState() => _ContainerScreenState();
}

class _ContainerScreenState extends State<ContainerScreen> {
  final _scroll = ScrollController();
  List<String>? _lines;
  String? _error;
  bool _busy = false;
  String? _status; // after a restart here (the overview's status is older)
  bool _updated = false;
  bool _updating = false;

  String get name => '${widget.container['name']}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await widget.gw.get('/api/v1/containers/${Uri.encodeComponent(name)}/logs?lines=300') as Map;
      setState(() {
        _lines = ((r['lines'] as List?) ?? const []).map((e) => shortTime('$e')).toList();
        _error = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
    } catch (e) {
      setState(() => _error = errText(e));
    }
  }

  Future<void> _restart() async {
    if (!await confirm(context, 'Restart $name?', 'It stops for a moment; whoever uses it now is cut off.', 'Restart')) return;
    setState(() => _busy = true);
    try {
      await widget.gw.post('/api/v1/containers/${Uri.encodeComponent(name)}/restart');
      if (mounted) toast(context, '$name restarted');
      setState(() => _status = 'restarted just now');
      await _load();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _update() async {
    if (!await confirm(
      context,
      'Update $name?',
      'It is recreated on the newer image already downloaded, and stops for a minute. If it does not come up healthy, '
          'the old image is put back on its own.',
      'Update',
    )) {
      return;
    }
    setState(() {
      _busy = true;
      _updating = true;
    });
    final path = '/api/v1/containers/${Uri.encodeComponent(name)}/update';
    try {
      await widget.gw.post(path); // starts it; the server answers at once and works in the background
      Map r;
      var misses = 0;
      while (true) {
        await Future<void>.delayed(const Duration(seconds: 3));
        if (!mounted) return;
        try {
          r = await widget.gw.get(path) as Map;
          misses = 0;
        } on ApiError catch (e) {
          if (e.code != 0 || ++misses > 10) rethrow; // a moment without the server (e.g. Wi-Fi): keep asking
          continue;
        }
        if (r['running'] != true) break;
      }
      if (r['code'] != 200) throw ApiError((r['code'] as num?)?.toInt() ?? 500, '${r['error'] ?? 'the update failed'}', r);
      if (mounted) toast(context, '$name now runs the new ${r['image'] ?? 'image'}');
      setState(() {
        _updated = true;
        _status = 'updated just now';
      });
    } catch (e) {
      final log = e is ApiError ? ((e.body?['log'] as List?) ?? const []).map((l) => '$l').toList() : const <String>[];
      if (e is ApiError && e.body?['rolled_back'] == true) setState(() => _updated = true); // nothing newer is left
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.history_rounded),
            title: const Text('Not updated'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(errText(e)),
                if (log.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('What the new one said:', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: TokensDark.surfaceLowest, borderRadius: BorderRadius.circular(10)),
                    child: SelectableText(log.map(shortTime).join('\n'), style: mono.copyWith(fontSize: 11, color: const Color(0xFFDAD3DC))),
                  ),
                ],
              ],
            ),
            actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _updating = false;
        });
        await _load();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = widget.container;
    final up = '${_status ?? c['status'] ?? ''}'.toLowerCase().startsWith(RegExp(r'up|restarted|updated'));
    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [IconButton(icon: const Icon(Icons.refresh_rounded), tooltip: 'Refresh', onPressed: _busy ? null : _load)],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(20)),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: up ? Forge.ok : Forge.bad,
                      boxShadow: [BoxShadow(color: (up ? Forge.ok : Forge.bad).withValues(alpha: 0.7), blurRadius: 8)],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${_status ?? c['status'] ?? ''}', style: Theme.of(context).textTheme.titleSmall),
                        Text(
                          [
                            '${c['version'] ?? c['image'] ?? ''}',
                            if (c['update_ready'] == true && !_updated) 'a newer image is ready',
                          ].where((e) => e.isNotEmpty).join(' · '),
                          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _restart,
                    icon: _busy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.restart_alt_rounded),
                    label: const Text('Restart'),
                  ),
                ],
              ),
            ),
          ),
          if (c['update_ready'] == true && !_updated)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: FilledButton.icon(
                onPressed: _busy ? null : _update,
                icon: _updating
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.system_update_alt_rounded),
                label: Text(_updating ? 'Updating: waiting for it to come up healthy…' : 'Update to the newer image'),
              ),
            ),
          Expanded(
            child: _error != null
                ? EmptyState(icon: Icons.error_outline_rounded, text: _error!)
                : _lines == null
                ? const Center(child: CircularProgressIndicator())
                : _lines!.isEmpty
                ? const EmptyState(icon: Icons.notes_rounded, text: 'Nothing in its log yet.')
                : Container(
                    margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    decoration: BoxDecoration(color: TokensDark.surfaceLowest, borderRadius: BorderRadius.circular(16)),
                    clipBehavior: Clip.antiAlias,
                    child: Scrollbar(
                      controller: _scroll,
                      child: ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(12),
                        itemCount: _lines!.length,
                        itemBuilder: (_, i) {
                          final l = _lines![i];
                          final bad = RegExp(r'\b(ERROR|FATAL|CRITICAL|panic|Traceback)\b', caseSensitive: false).hasMatch(l);
                          final warn = !bad && RegExp(r'\b(WARN|WARNING)\b', caseSensitive: false).hasMatch(l);
                          return SelectableText(
                            l,
                            style: mono.copyWith(
                              fontSize: 11.5,
                              height: 1.4,
                              color: bad
                                  ? const Color(0xFFFF8A8A)
                                  : warn
                                  ? const Color(0xFFFFC46B)
                                  : const Color(0xFFDAD3DC),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
