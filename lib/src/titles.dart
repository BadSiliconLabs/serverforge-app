import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'ui.dart';

/// The catalog's statuses, as people say them.
const statusText = {
  'have': 'In the library',
  'pending': 'Downloading',
  'added': 'Wanted',
  'wanted': 'Wanted',
  'known': 'Known',
  'unavailable': 'Not found yet',
  'upcoming': 'Upcoming',
  'not found': 'Not found',
  'error': 'Problem',
};

String statusLabel(Object? status) => statusText['$status'] ?? '$status';

/// "Dune (2021)"
String titleYear(Map x) => '${x['title'] ?? x['query']}${x['year'] != null ? ' (${x['year']})' : ''}';

/// Downloads use the home connection and disk: one question before a title goes on the wanted list.
Future<bool> confirmGet(BuildContext context, Map x) =>
    confirm(context, 'Get ${titleYear(x)}?', 'It goes on the wanted list and is downloaded to the server.', 'Get it');

/// A poster (or a placeholder with the title's initial), 2:3, with rounded corners.
Widget poster(String? url, {double w = 56, String? title}) => Builder(
  builder: (context) {
    final cs = Theme.of(context).colorScheme;
    final blank = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [cs.surfaceContainerHighest, cs.surfaceContainerHigh], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      ),
      child: Center(
        child: title == null || title.isEmpty
            ? Icon(Icons.movie_rounded, color: cs.onSurfaceVariant, size: w * 0.4)
            : Text(
                title[0].toUpperCase(),
                style: Forge.head(w * 0.42, weight: FontWeight.w700, color: cs.onSurfaceVariant),
              ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(w < 50 ? 7 : 11),
      child: SizedBox(
        width: w,
        height: w * 1.5,
        child: url == null ? blank : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => blank),
      ),
    );
  },
);

/// A title's status as a small coloured pill ("In the library", "Wanted"...).
class StatusPill extends StatelessWidget {
  final String status;
  const StatusPill(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = switch (status) {
      'have' => Forge.ok,
      'pending' || 'added' || 'wanted' => Forge.ember,
      'upcoming' => const Color(0xFF8E5CF6),
      'not found' || 'error' => Forge.bad,
      _ => Theme.of(context).colorScheme.outline,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
      child: Text(
        statusLabel(status),
        style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A search result: poster, title, year, status; Get and "know it" when it is not on the list yet.
class LookupTile extends StatelessWidget {
  final Map x;
  final bool done; // just got or kept here
  final VoidCallback onGet, onKnow;
  final VoidCallback? onTap;
  const LookupTile({super.key, required this.x, required this.onGet, required this.onKnow, this.done = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final meta = [if (x['year'] != null) '${x['year']}', if (x['artist'] != null) '${x['artist']}'].join(' · ');
    final st = x['status'] as String?;
    return Material(
      color: cs.surfaceContainer,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              poster(x['poster'] as String?, w: 58, title: '${x['title'] ?? ''}'),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
                    if (meta.isNotEmpty) ...[const SizedBox(height: 2), Text(meta, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))],
                    if (st != null || done) ...[const SizedBox(height: 6), StatusPill(st ?? 'wanted')],
                  ],
                ),
              ),
              if (st == null && !done) ...[
                IconButton(tooltip: 'Know it, don\'t download', icon: const Icon(Icons.bookmark_add_outlined), onPressed: onKnow),
                FilledButton(
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14), visualDensity: VisualDensity.compact),
                  onPressed: onGet,
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.download_rounded, size: 18), SizedBox(width: 4), Text('Get')]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
