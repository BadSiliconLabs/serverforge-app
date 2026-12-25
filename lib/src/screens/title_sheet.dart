import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../dates.dart';
import '../ui.dart';
import 'media.dart' show poster;

/// A title on the list: what we know, what to do with it, and (for a film in a series) the rest of the series.
Future<void> showTitleSheet(BuildContext context, Gateway gw, Map x, {required Future<void> Function(String path, Map body, String done) act}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (ctx, scroll) => _TitleSheet(gw: gw, x: x, act: act, scroll: scroll),
      ),
    );

class _TitleSheet extends StatelessWidget {
  final Gateway gw;
  final Map x;
  final Future<void> Function(String path, Map body, String done) act;
  final ScrollController scroll;
  const _TitleSheet({required this.gw, required this.x, required this.act, required this.scroll});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final st = '${x['status'] ?? ''}';
    final d = releaseDate(x);
    final when = d == null ? (x['year'] != null ? '${x['year']}' : null) : (isUpcoming(x) ? outOn(d) : '${d.year}');
    Future<void> run(String path, Map body, String done) async {
      Navigator.pop(context);
      await act(path, body, done);
    }

    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            poster(x['poster'] as String?, w: 96),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${x['title'] ?? x['query']}', style: t.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    [when, if (x['kind'] == 'show') 'Show', if (x['collection_name'] != null) '${x['collection_name']}'].whereType<String>().join(' · '),
                    style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  if ('${x['note'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 8), Text('${x['note']}', style: t.bodySmall)],
                  if (x['requested_by'] != null && !'${x['note'] ?? ''}'.contains('${x['requested_by']}'))
                    Text('asked by ${x['requested_by']}', style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (['known', 'unavailable', 'not found', 'error'].contains(st))
              FilledButton.icon(onPressed: () => run('', {'status': 'wanted'}, 'wanted'), icon: const Icon(Icons.download), label: const Text('Get it')),
            if (['pending', 'added'].contains(st))
              OutlinedButton.icon(
                onPressed: () => run('', {'status': 'known'}, 'kept as known, not downloaded'),
                icon: const Icon(Icons.bookmark_border),
                label: const Text('Don\'t download'),
              ),
            TextButton.icon(onPressed: () => run('/forget', {}, 'removed'), icon: const Icon(Icons.delete_outline), label: const Text('Remove from the list')),
          ],
        ),
        if (x['kind'] == 'movie' && x['tmdb'] != null) _Series(gw: gw, tmdb: '${x['tmdb']}'),
      ],
    );
  }
}

/// The film series (prequels, sequels) with what is here and what is not.
class _Series extends StatefulWidget {
  final Gateway gw;
  final String tmdb;
  const _Series({required this.gw, required this.tmdb});
  @override
  State<_Series> createState() => _SeriesState();
}

class _SeriesState extends State<_Series> {
  late final Future<Map> _f = widget.gw.get('/api/v1/media/related?q=${Uri.encodeQueryComponent('tmdb:${widget.tmdb}')}&kind=movie').then((r) => r as Map);
  final Set<String> _sent = {};

  Future<void> _get(Map m) async {
    final title = '${m['title']}${m['year'] != null ? ' (${m['year']})' : ''}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Get $title?'),
        content: const Text('It goes on the wanted list and is downloaded to the server.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Get it')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.gw.post('/api/v1/media/titles', {'query': m['want'], 'kind': 'movie'});
      setState(() => _sent.add('${m['want']}'));
      if (mounted) toast(context, '$title: on the list');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map>(
    future: _f,
    builder: (context, snap) {
      final items = ((snap.data?['items'] as List?) ?? const []).cast<Map>();
      if (snap.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (items.length < 2) return const SizedBox.shrink(); // not part of a series (or it could not be looked up)
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          Text('The series', style: Theme.of(context).textTheme.titleMedium),
          for (final m in items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: poster(m['poster'] as String?, w: 36),
              title: Text('${m['title']}'),
              subtitle: Text(
                [if (m['year'] != null) '${m['year']}', if (m['status'] != null) m['status'] == 'have' ? 'in the library' : '${m['status']}'].join(' · '),
              ),
              trailing: m['status'] != null || _sent.contains('${m['want']}')
                  ? const Icon(Icons.check)
                  : FilledButton.tonal(onPressed: () => _get(m), child: const Text('Get')),
            ),
        ],
      );
    },
  );
}
