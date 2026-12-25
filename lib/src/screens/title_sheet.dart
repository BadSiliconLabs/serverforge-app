import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../dates.dart';
import '../theme.dart';
import '../titles.dart';
import '../ui.dart';
import '../widgets.dart';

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

    final title = '${x['title'] ?? x['query']}';
    final chips = [
      when,
      if (x['kind'] == 'show') 'Show' else if (x['kind'] == 'album') 'Album' else 'Film',
      if (x['collection_name'] != null) '${x['collection_name']}',
    ].whereType<String>().toList();
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
              ),
              child: poster(x['poster'] as String?, w: 112, title: title),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Forge.head(24, weight: FontWeight.w700, spacing: -0.5)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (st.isNotEmpty) StatusPill(st),
                      for (final c in chips)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(99)),
                          child: Text(
                            c,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
                          ),
                        ),
                    ],
                  ),
                  if ('${x['note'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 10), Text('${x['note']}', style: t.bodySmall)],
                  if (x['requested_by'] != null && !'${x['note'] ?? ''}'.contains('${x['requested_by']}')) ...[
                    const SizedBox(height: 6),
                    Text('asked by ${x['requested_by']}', style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        if (['known', 'unavailable', 'not found', 'error'].contains(st)) ...[
          GlowButton(
            onPressed: () => run('', {'status': 'wanted'}, 'wanted'),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.download_rounded, color: Color(0xFF1A0E05)),
                SizedBox(width: 8),
                Text('Get it'),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            if (['pending', 'added'].contains(st))
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => run('', {'status': 'known'}, 'kept as known, not downloaded'),
                  icon: const Icon(Icons.bookmark_rounded),
                  label: const Text('Don\'t download'),
                ),
              ),
            if (['pending', 'added'].contains(st)) const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: cs.error,
                  side: BorderSide(color: cs.error.withValues(alpha: 0.4)),
                ),
                onPressed: () => run('/forget', {}, 'removed'),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Remove'),
              ),
            ),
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
    final ok = await confirmGet(context, m);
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
          const SizedBox(height: 26),
          Text('The series', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(
            height: 232,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final m = items[i];
                final have = m['status'] != null || _sent.contains('${m['want']}');
                return SizedBox(
                  width: 100,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      poster(m['poster'] as String?, w: 100, title: '${m['title'] ?? ''}'),
                      const SizedBox(height: 6),
                      Text(
                        '${m['title']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      have
                          ? StatusPill('${m['status'] ?? 'wanted'}')
                          : SizedBox(
                              height: 30,
                              child: FilledButton.tonal(
                                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12), visualDensity: VisualDensity.compact),
                                onPressed: () => _get(m),
                                child: Text(m['year'] != null ? 'Get · ${m['year']}' : 'Get', style: const TextStyle(fontSize: 12)),
                              ),
                            ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      );
    },
  );
}
