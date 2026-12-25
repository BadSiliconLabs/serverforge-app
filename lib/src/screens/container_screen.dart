import 'package:material_ui/material_ui.dart';

import '../api.dart';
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = widget.container;
    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _busy ? null : _load),
          IconButton(icon: const Icon(Icons.restart_alt), tooltip: 'Restart', onPressed: _busy ? null : _restart),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            dense: true,
            title: Text([c['version'] ?? c['image'], _status ?? c['status']].whereType<Object>().join(' · ')),
            subtitle: c['update_ready'] == true ? const Text('A newer image is ready') : null,
            trailing: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : null,
          ),
          const Divider(height: 1),
          Expanded(
            child: _error != null
                ? EmptyState(icon: Icons.error_outline, text: _error!)
                : _lines == null
                ? const Center(child: CircularProgressIndicator())
                : _lines!.isEmpty
                ? const EmptyState(icon: Icons.notes, text: 'Nothing in its log yet.')
                : Container(
                    color: cs.surfaceContainerLowest,
                    child: Scrollbar(
                      controller: _scroll,
                      child: ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(12),
                        itemCount: _lines!.length,
                        itemBuilder: (_, i) => SelectableText(_lines![i], style: mono.copyWith(fontSize: 11.5)),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
