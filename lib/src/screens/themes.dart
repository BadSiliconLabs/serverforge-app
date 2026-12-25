import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';

/// Jellyfin's look: Forge (serverforge's own, as this app), a community theme (pinned to a release and its
/// SHA-256), or Jellyfin's own. The server keeps the choice for every run; your own Custom CSS stays.
class JellyfinThemesScreen extends StatefulWidget {
  final Gateway gw;
  const JellyfinThemesScreen({super.key, required this.gw});
  @override
  State<JellyfinThemesScreen> createState() => _JellyfinThemesScreenState();
}

class _JellyfinThemesScreenState extends State<JellyfinThemesScreen> {
  Key _k = UniqueKey();
  String? _busy;

  Future<void> _apply(Map t) async {
    final id = '${t['id']}';
    final outside = ((t['outside'] as List?) ?? const []).cast<String>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(id == 'none' ? 'Back to Jellyfin\'s own look?' : 'Use ${t['name']} for Jellyfin?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                id == 'none'
                    ? 'The theme goes; Custom CSS of your own stays.'
                    : 'Everyone who opens Jellyfin in a browser sees it (the TV and phone apps keep their own look). Custom CSS of your own stays, after it.',
              ),
              if (t['source'] != null) ...[
                const SizedBox(height: 12),
                Text('From ${t['author']}: ${t['source']}', style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 4),
                SelectableText('SHA-256 ${t['sha256']}', style: mono.copyWith(fontSize: 11)),
              ],
              if (outside.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('It loads from outside: ${outside.join('; ')}.', style: const TextStyle(fontSize: 13)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(id == 'none' ? 'Take it away' : 'Use it')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = id);
    try {
      final r = await widget.gw.post('/api/v1/plugins/jellyfin/theme', {'id': id}) as Map;
      if (mounted) toast(context, id == 'none' ? 'Jellyfin has its own look again' : '${r['name']} is on: reload Jellyfin in the browser');
      setState(() => _k = UniqueKey());
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Jellyfin theme')),
    body: Loader<Map>(
      key: _k,
      load: () async => await widget.gw.get('/api/v1/plugins/jellyfin/themes') as Map,
      builder: (context, d, reload) {
        final themes = ((d['themes'] as List?) ?? const []).cast<Map>();
        final current = d['current'] as String?;
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              for (final t in [
                ...themes,
                {'id': 'none', 'name': 'Jellyfin\'s own', 'description': 'Jellyfin as it comes.', 'outside': <String>[]},
              ])
                _ThemeCard(
                  t: t,
                  on: t['id'] == current || (t['id'] == 'none' && current == null),
                  busy: _busy == t['id'],
                  onTap: _busy == null ? () => _apply(t) : null,
                ),
              if (d['your_own_css'] == true)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                  child: Text(
                    'Jellyfin has Custom CSS of your own too (Dashboard > Branding): it stays, after the theme.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _ThemeCard extends StatelessWidget {
  final Map t;
  final bool on, busy;
  final VoidCallback? onTap;
  const _ThemeCard({required this.t, required this.on, required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final outside = ((t['outside'] as List?) ?? const []).cast<String>();
    final forge = t['id'] == 'forge';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tokens.radiusCard),
        side: on ? BorderSide(color: cs.primary, width: 2) : BorderSide.none,
      ),
      child: InkWell(
        onTap: on ? null : onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 8,
              decoration: BoxDecoration(
                gradient: forge ? Forge.glow : null,
                color: forge ? null : (t['id'] == 'none' ? const Color(0xFF00A4DC) : cs.surfaceContainerHighest),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('${t['name']}', style: Theme.of(context).textTheme.titleMedium)),
                      if (busy)
                        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      else if (on)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(99)),
                          child: Text(
                            'On',
                            style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  if (t['author'] != null)
                    Text(
                      [t['author'], t['version'], t['license']].whereType<String>().join(' · '),
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5),
                    ),
                  const SizedBox(height: 6),
                  Text('${t['description'] ?? ''}'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(outside.isEmpty ? Icons.lock_rounded : Icons.public_rounded, size: 16, color: cs.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          outside.isEmpty ? 'Nothing loaded from outside' : 'Loads from outside: ${outside.join('; ')}',
                          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
