import 'package:material_ui/material_ui.dart';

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

/// A poster (or a placeholder), 2:3.
Widget poster(String? url, {double w = 56}) => ClipRRect(
  borderRadius: BorderRadius.circular(6),
  child: SizedBox(
    width: w,
    height: w * 1.5,
    child: url == null
        ? const ColoredBox(color: Color(0x22888888), child: Icon(Icons.movie_outlined))
        : Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const ColoredBox(color: Color(0x22888888), child: Icon(Icons.movie_outlined)),
          ),
  ),
);

/// A search result: poster, title, year, status; Get and "know it" when it is not on the list yet.
class LookupTile extends StatelessWidget {
  final Map x;
  final bool done; // just got or kept here
  final VoidCallback onGet, onKnow;
  final VoidCallback? onTap;
  const LookupTile({super.key, required this.x, required this.onGet, required this.onKnow, this.done = false, this.onTap});

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    leading: poster(x['poster'] as String?, w: 44),
    title: Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text(
      [if (x['year'] != null) '${x['year']}', if (x['artist'] != null) '${x['artist']}', if (x['status'] != null) statusLabel(x['status'])].join(' · '),
    ),
    trailing: x['status'] != null || done
        ? const Icon(Icons.check)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(tooltip: 'Know it, don\'t download', icon: const Icon(Icons.bookmark_border), onPressed: onKnow),
              FilledButton.tonal(onPressed: onGet, child: const Text('Get')),
            ],
          ),
    onTap: onTap,
  );
}
