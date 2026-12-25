import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../dates.dart';
import '../theme.dart';
import '../titles.dart';
import '../ui.dart';
import 'import_list.dart';
import 'title_sheet.dart';

/// The family's catalog: find a title and get it, see the list, pick from a franchise.
class MediaTab extends StatefulWidget {
  final Gateway gw;
  const MediaTab({super.key, required this.gw});
  @override
  State<MediaTab> createState() => _MediaTabState();
}

class _MediaTabState extends State<MediaTab> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this);
  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TabBar(
        controller: _tabs,
        tabs: const [
          Tab(text: 'Find'),
          Tab(text: 'My list'),
          Tab(text: 'Franchise'),
        ],
      ),
      Expanded(
        child: TabBarView(
          controller: _tabs,
          children: [
            _Find(gw: widget.gw),
            _MyList(gw: widget.gw),
            _Franchise(gw: widget.gw),
          ],
        ),
      ),
    ],
  );
}

/// The status (coloured), the year, and the catalog's note (which already says who asked when the
/// request came from Jellyseerr).
class _Find extends StatefulWidget {
  final Gateway gw;
  const _Find({required this.gw});
  @override
  State<_Find> createState() => _FindState();
}

class _FindState extends State<_Find> with AutomaticKeepAliveClientMixin {
  final _q = TextEditingController();
  String _kind = 'movie';
  List<Map> _results = [];
  bool _busy = false;
  String? _msg;
  int _seq = 0;
  final Set<String> _sent = {};

  @override
  bool get wantKeepAlive => true;

  Future<void> _search() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    final seq = ++_seq;
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      final r = await widget.gw.get('/api/v1/media/lookup?${Uri(queryParameters: {'q': q, 'kind': _kind}).query}');
      if (seq != _seq || !mounted) return;
      setState(() {
        _results = (r is List ? r : const []).cast<Map>();
        _msg = _results.isEmpty ? 'Nothing found for "$q"' : null;
      });
    } catch (e) {
      if (seq == _seq && mounted) setState(() => _msg = errText(e));
    } finally {
      if (seq == _seq && mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add(Map x, {bool know = false}) async {
    final title = '${x['title']}${x['year'] != null ? ' (${x['year']})' : ''}';
    final ok = know || await confirmGet(context, x);
    if (!ok) return;
    try {
      final r = await widget.gw.post('/api/v1/media/titles', {'query': x['want'], 'kind': _kind, if (know) 'status': 'known'});
      final note = r is Map && r['wanted'] is Map ? (r['wanted'] as Map)['note'] : null;
      setState(() => _sent.add('${x['want']}'));
      if (mounted) toast(context, know ? '$title: recorded, not downloaded' : '$title: ${note ?? 'on the list'}');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SearchBar(
            controller: _q,
            hintText:
                'Search ${_kind == 'movie'
                    ? 'movies'
                    : _kind == 'show'
                    ? 'shows'
                    : 'albums'}',
            leading: const Icon(Icons.search),
            onSubmitted: (_) => _search(),
            textInputAction: TextInputAction.search,
            trailing: [if (_busy) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'movie', label: Text('Movies'), icon: Icon(Icons.movie_rounded)),
              ButtonSegment(value: 'show', label: Text('Shows'), icon: Icon(Icons.tv_rounded)),
              ButtonSegment(value: 'album', label: Text('Albums'), icon: Icon(Icons.album_rounded)),
            ],
            selected: {_kind},
            onSelectionChanged: (v) {
              setState(() {
                _kind = v.first;
                _results = [];
              });
              _search();
            },
          ),
        ),
        Expanded(
          child: _results.isEmpty
              ? EmptyState(icon: _msg == null ? Icons.search : Icons.search_off, text: _msg ?? 'Find a movie, show or album, then get it or keep it as known.')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                  itemCount: _results.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final x = _results[i];
                    final sent = _sent.contains('${x['want']}');
                    return LookupTile(
                      x: x,
                      done: sent,
                      onGet: () => _add(x),
                      onKnow: () => _add(x, know: true),
                      onTap: x['overview'] == null
                          ? null
                          : () => showModalBottomSheet<void>(
                              context: context,
                              showDragHandle: true,
                              builder: (_) => Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 32), child: Text('${x['overview']}')),
                            ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _MyList extends StatefulWidget {
  final Gateway gw;
  const _MyList({required this.gw});
  @override
  State<_MyList> createState() => _MyListState();
}

class _MyListState extends State<_MyList> {
  String? _filter;
  Key _k = UniqueKey();

  Future<void> _menu(Map x) async {
    final st = x['status'] as String? ?? '';
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(titleYear(x), style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
            ),
            if (['known', 'unavailable', 'not found', 'error'].contains(st))
              ListTile(leading: const Icon(Icons.download_rounded), title: const Text('Get it'), onTap: () => Navigator.pop(context, 'get')),
            if (['pending', 'added'].contains(st))
              ListTile(leading: const Icon(Icons.bookmark_rounded), title: const Text('Don\'t download'), onTap: () => Navigator.pop(context, 'know')),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Remove from the list'),
              onTap: () => Navigator.pop(context, 'forget'),
            ),
          ],
        ),
      ),
    );
    switch (v) {
      case 'get':
        await _act(x, '', {'status': 'wanted'}, 'wanted');
      case 'know':
        await _act(x, '', {'status': 'known'}, 'kept as known, not downloaded');
      case 'forget':
        await _act(x, '/forget', {}, 'removed');
    }
  }

  Future<void> _act(Map x, String path, Map body, String done) async {
    try {
      await widget.gw.post('/api/v1/media/titles/${x['id']}$path', body);
      if (mounted) toast(context, '${x['title'] ?? x['query']}: $done');
      setState(() => _k = UniqueKey());
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: [
                  for (final f in [null, 'upcoming', 'added', 'pending', 'have', 'known', 'unavailable'])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilterChip(
                        label: Text(f == null ? 'All' : statusText[f]!),
                        selected: _filter == f,
                        onSelected: (_) => setState(() {
                          _filter = f;
                          _k = UniqueKey();
                        }),
                      ),
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Import a list',
            icon: const Icon(Icons.playlist_add),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ImportListScreen(gw: widget.gw)));
              setState(() => _k = UniqueKey());
            },
          ),
        ],
      ),
      Expanded(
        child: Loader<List>(
          key: _k,
          load: () async {
            if (_filter == 'upcoming') return upcoming(((await widget.gw.get('/api/v1/media/titles')) as List).cast<Map>());
            return (await widget.gw.get('/api/v1/media/titles${_filter == null ? '' : '?status=${Uri.encodeQueryComponent(_filter!)}'}')) as List;
          },
          builder: (context, items, reload) => items.isEmpty
              ? EmptyState(
                  icon: Icons.playlist_add,
                  text: _filter == 'upcoming'
                      ? 'Nothing on your list is waiting for its release.'
                      : _filter == null
                      ? 'Nothing on your list yet. Find a title and get it.'
                      : 'Nothing ${(statusText[_filter] ?? _filter!).toLowerCase()} right now.',
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 160,
                    childAspectRatio: 0.52,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 14,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final x = items[i] as Map;
                    return _PosterCard(
                      x: x,
                      onTap: () => showTitleSheet(context, widget.gw, x, act: (path, body, done) => _act(x, path, body, done)),
                      onMenu: () => _menu(x),
                    );
                  },
                ),
        ),
      ),
    ],
  );
}

class _Franchise extends StatefulWidget {
  final Gateway gw;
  const _Franchise({required this.gw});
  @override
  State<_Franchise> createState() => _FranchiseState();
}

class _FranchiseState extends State<_Franchise> with AutomaticKeepAliveClientMixin {
  final _q = TextEditingController();
  Map? _d;
  bool _busy = false;
  String? _msg;
  final Set<int> _pick = {};

  @override
  bool get wantKeepAlive => true;

  Future<void> _load({String? source}) async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _busy = true;
      _msg = null;
      _pick.clear();
    });
    try {
      final d = await widget.gw.get('/api/v1/media/franchise?${Uri(queryParameters: {'q': q, 'source': ?source}).query}') as Map;
      setState(() {
        _d = d;
        _msg = d['error'] as String?;
      });
    } catch (e) {
      setState(() => _msg = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _get() async {
    final items = ((_d?['items'] as List?) ?? []).cast<Map>();
    final pick = [for (final i in _pick) items[i]];
    final ok = await confirm(
      context,
      'Get ${plural(pick.length, 'title')}?',
      '${pick.map((x) => '• ${titleYear(x)}').join('\n')}\n\nThey go on the wanted list and are downloaded to the server.',
      'Get them',
    );
    if (ok != true) return;
    try {
      final r = await widget.gw.post('/api/v1/media/franchise', {
        'items': [
          for (final x in pick) {'kind': x['kind'], 'tmdb': x['tmdb'], 'title': x['title'], 'year': x['year']},
        ],
      });
      if (mounted) toast(context, '${plural(((r as Map)['wanted'] as List? ?? []).length, 'title')} added to your list');
      await _load(source: _d?['source'] as String?);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final items = ((_d?['items'] as List?) ?? []).cast<Map>();
    final alts = ((_d?['alternatives'] as List?) ?? []).cast<Map>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SearchBar(
            controller: _q,
            hintText: 'A franchise, e.g. Marvel Cinematic Universe',
            leading: const Icon(Icons.collections_bookmark_outlined),
            onSubmitted: (_) => _load(),
            trailing: [if (_busy) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))],
          ),
        ),
        if (_d != null && _msg == null)
          ListTile(
            title: Text('${_d!['name'] ?? ''}', style: Theme.of(context).textTheme.titleMedium),
            subtitle: Text('${items.length} titles · you have ${items.where((x) => x['status'] == 'have').length}'),
            trailing: TextButton(
              onPressed: () => setState(() {
                for (var i = 0; i < items.length; i++) {
                  if (items[i]['status'] == null) _pick.add(i);
                }
              }),
              child: const Text('All missing'),
            ),
          ),
        if (alts.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('Not the one?')),
                for (final a in alts.take(5))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ActionChip(
                      label: Text('${a['name']}'),
                      onPressed: () => _load(source: a['source'] as String?),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? EmptyState(
                  icon: _msg == null ? Icons.collections_bookmark_outlined : Icons.search_off,
                  text: _msg ?? 'A whole series or universe at once: search its name, tick what you want.',
                )
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final x = items[i];
                    final st = x['status'] as String?;
                    return CheckboxListTile(
                      value: st != null || _pick.contains(i),
                      onChanged: st != null ? null : (v) => setState(() => v == true ? _pick.add(i) : _pick.remove(i)),
                      secondary: poster(x['poster'] as String?, w: 36),
                      title: Text('${x['title']}'),
                      subtitle: Text([if (x['year'] != null) '${x['year']}', if (st != null) statusText[st] ?? st].join(' · ')),
                    );
                  },
                ),
        ),
        if (_pick.isNotEmpty)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(onPressed: _get, icon: const Icon(Icons.download), label: Text('Get ${_pick.length}')),
            ),
          ),
      ],
    );
  }
}

/// A title on the list: the poster with its status on it, the name and one line below.
class _PosterCard extends StatelessWidget {
  final Map x;
  final VoidCallback onTap, onMenu;
  const _PosterCard({required this.x, required this.onTap, required this.onMenu});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final st = '${x['shown'] ?? x['status'] ?? ''}';
    final color = switch (st) {
      'have' => Forge.ok,
      'pending' || 'added' || 'wanted' => Forge.ember,
      'upcoming' => const Color(0xFF8E5CF6),
      'not found' || 'error' => Forge.bad,
      _ => cs.outline,
    };
    final d = releaseDate(x);
    final line = d != null && isUpcoming(x)
        ? outOn(d)
        : (x['year'] != null ? '${x['year']}' : (x['requested_by'] != null ? 'asked by ${x['requested_by']}' : ''));
    final url = x['poster'] as String?;
    Widget blank() => Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [cs.surfaceContainerHighest, cs.surfaceContainer], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(10),
      child: Text(
        '${x['title'] ?? x['query']}',
        textAlign: TextAlign.center,
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        style: Forge.head(14, color: cs.onSurfaceVariant),
      ),
    );
    return InkWell(
      onTap: onTap,
      onLongPress: onMenu,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 2 / 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  url == null ? blank() : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => blank()),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0x00000000), Color(0x99000000)], begin: Alignment(0, 0.3), end: Alignment.bottomCenter),
                    ),
                  ),
                  if (st.isNotEmpty)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(7, 4, 9, 4),
                        decoration: BoxDecoration(color: const Color(0xB3000000), borderRadius: BorderRadius.circular(99)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: color.withValues(alpha: 0.8), blurRadius: 6)],
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              statusLabel(st),
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('${x['title'] ?? x['query']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
          if (line.isNotEmpty)
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}
