import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';

/// A watchlist from elsewhere (IMDb or Letterboxd CSV export, Trakt JSON export, one title per line)
/// onto the list: wanted (downloaded) or known (recorded).
class ImportListScreen extends StatefulWidget {
  final Gateway gw;
  const ImportListScreen({super.key, required this.gw});
  @override
  State<ImportListScreen> createState() => _ImportListScreenState();
}

class _ImportListScreenState extends State<ImportListScreen> {
  final _text = TextEditingController();
  String _status = 'wanted';
  bool _busy = false;
  Map? _result;
  String? _file;

  int get _lines => _text.text.split('\n').where((l) => l.trim().isNotEmpty && !l.trim().startsWith('#')).length;

  Future<void> _open() async {
    final f = await FilePicker.pickFile(dialogTitle: 'A watchlist export (.csv, .json, .txt)');
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) {
      if (mounted) toast(context, 'That file is larger than 2 MB');
      return;
    }
    setState(() {
      _text.text = utf8.decode(bytes, allowMalformed: true);
      _file = f.name;
      _result = null;
    });
  }

  Future<void> _import() async {
    if (_text.text.trim().isEmpty) return;
    if (_status == 'wanted' &&
        await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Get everything on this list?'),
                content: Text('About ${plural(_lines, 'line')}: each title goes on the wanted list and is downloaded to the server.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Get them')),
                ],
              ),
            ) !=
            true) {
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await widget.gw.post('/api/v1/media/import', {'text': _text.text, 'status': _status}) as Map;
      setState(() => _result = r);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = _result;
    final failed = ((r?['failed'] as List?) ?? const []).map((e) => '$e').toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Import a list')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            'An IMDb list or Letterboxd watchlist export (CSV), a Trakt export (JSON), or one title per line, like "Heat (1995)".',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: _open, icon: const Icon(Icons.file_open_outlined), label: Text(_file ?? 'Open an export file')),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            minLines: 6,
            maxLines: 14,
            onChanged: (_) => setState(() => _result = null),
            decoration: const InputDecoration(hintText: 'Or paste the list here', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'wanted', label: Text('Get them'), icon: Icon(Icons.download)),
              ButtonSegment(value: 'known', label: Text('Just record them'), icon: Icon(Icons.bookmark_border)),
            ],
            selected: {_status},
            onSelectionChanged: (v) => setState(() => _status = v.first),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy || _text.text.trim().isEmpty ? null : _import,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Import'),
            ),
          ),
          if (r != null) ...[
            const SizedBox(height: 16),
            Card.filled(
              color: cs.surfaceContainerHigh,
              child: ListTile(
                leading: Icon(Icons.check_circle, color: cs.primary),
                title: Text('${plural((r['listed'] as num? ?? 0).toInt(), 'title')} added'),
                subtitle: Text(
                  [
                    if ((r['already'] as num? ?? 0) > 0) '${r['already']} already on the list',
                    if (failed.isNotEmpty) '${failed.length} not added',
                    if (r['next'] != null) '${r['next']}',
                  ].join(' · '),
                ),
              ),
            ),
            for (final f in failed)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(f, style: TextStyle(color: cs.error)),
              ),
          ],
        ],
      ),
    );
  }
}
