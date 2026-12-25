import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../share.dart';
import '../titles.dart';
import '../ui.dart';

/// A title shared from another app: looked up, and got (or kept as known) with one tap.
class WantSharedScreen extends StatefulWidget {
  final Gateway gw;
  final String text;
  const WantSharedScreen({super.key, required this.gw, required this.text});
  @override
  State<WantSharedScreen> createState() => _WantSharedScreenState();
}

class _WantSharedScreenState extends State<WantSharedScreen> {
  late final SharedQuery? _guess = guessQuery(widget.text);
  late final _q = TextEditingController(text: _guess?.query ?? '');
  late String _kind = _guess?.kind ?? 'movie';
  List<Map> _results = [];
  bool _busy = false;
  String? _msg;
  final Set<String> _done = {};

  @override
  void initState() {
    super.initState();
    if (_q.text.isNotEmpty) _search();
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      final r = await widget.gw.get('/api/v1/media/lookup?${Uri(queryParameters: {'q': q, 'kind': _kind}).query}');
      var list = (r is List ? r : const []).cast<Map>();
      final y = _guess?.year;
      if (y != null) {
        // the year the shared text named first
        list = [...list.where((x) => x['year'] == y), ...list.where((x) => x['year'] != y)];
      }
      setState(() {
        _results = list;
        _msg = list.isEmpty ? 'Nothing found for "$q". Try another spelling, or ${_kind == 'movie' ? 'shows' : 'movies'}.' : null;
      });
    } catch (e) {
      setState(() => _msg = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _get(Map x, {bool know = false}) async {
    final title = '${x['title']}${x['year'] != null ? ' (${x['year']})' : ''}';
    if (!know && !await confirmGet(context, x)) {
      return;
    }
    try {
      await widget.gw.post('/api/v1/media/titles', {'query': x['want'], 'kind': _kind, if (know) 'status': 'known'});
      setState(() => _done.add('${x['want']}'));
      if (mounted) toast(context, know ? '$title: kept as known' : '$title: on the list');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Get it')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              'Shared: ${widget.text.replaceAll(RegExp(r'\s+'), ' ')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SearchBar(
              controller: _q,
              hintText: 'Title',
              leading: const Icon(Icons.search),
              onSubmitted: (_) => _search(),
              trailing: [if (_busy) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'movie', label: Text('Movie')),
                ButtonSegment(value: 'show', label: Text('Show')),
                ButtonSegment(value: 'album', label: Text('Album')),
              ],
              selected: {_kind},
              onSelectionChanged: (v) {
                setState(() => _kind = v.first);
                _search();
              },
            ),
          ),
          if (_msg != null) Padding(padding: const EdgeInsets.all(16), child: Text(_msg!)),
          for (final x in _results.take(12))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: LookupTile(x: x, done: _done.contains('${x['want']}'), onGet: () => _get(x), onKnow: () => _get(x, know: true)),
            ),
        ],
      ),
    );
  }
}
