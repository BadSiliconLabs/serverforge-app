import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../download.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

String _size(num? b) {
  if (b == null) return '';
  const u = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = b.toDouble(), i = 0;
  while (v >= 1024 && i < u.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v < 10 && i > 0 ? v.toStringAsFixed(1) : v.round()} ${u[i]}';
}

IconData _icon(String name) {
  final e = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return switch (e) {
    'jpg' || 'jpeg' || 'png' || 'heic' || 'gif' || 'webp' => Icons.image_rounded,
    'mp4' || 'mkv' || 'mov' || 'avi' || 'webm' => Icons.movie_rounded,
    'mp3' || 'flac' || 'm4a' || 'ogg' || 'wav' || 'opus' => Icons.music_note_rounded,
    'pdf' => Icons.picture_as_pdf_rounded,
    'zip' || 'gz' || 'tgz' || 'xz' || '7z' || 'rar' || 'tar' => Icons.folder_zip_rounded,
    'txt' || 'md' || 'log' || 'csv' || 'json' || 'yaml' || 'yml' => Icons.description_rounded,
    _ => Icons.insert_drive_file_rounded,
  };
}

/// The NAS shares, read-only: browse them and save a file on the phone.
class FilesScreen extends StatelessWidget {
  final Gateway gw;
  const FilesScreen({super.key, required this.gw});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Files')),
    body: Loader<List>(
      load: () async => await gw.get('/api/v1/files') as List,
      builder: (context, shares, reload) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final s in shares.cast<Map>())
                  NavTile(
                    icon: Icons.folder_shared_rounded,
                    color: const Color(0xFF0EA5E9),
                    title: '${s['name']}',
                    subtitle: s['exists'] == true ? 'A share of the NAS' : 'Not there yet',
                    onTap: s['exists'] == true
                        ? () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => FolderScreen(gw: gw, share: '${s['name']}', path: ''),
                            ),
                          )
                        : null,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
            child: Text(
              'Read-only here. To add or change files, use the share from a computer (Samba) or the photos and cloud apps.',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
            ),
          ),
        ],
      ),
    ),
  );
}

class FolderScreen extends StatelessWidget {
  final Gateway gw;
  final String share, path;
  const FolderScreen({super.key, required this.gw, required this.share, required this.path});

  String _q(String p) => Uri(queryParameters: {'path': p}).query;

  Future<void> _save(BuildContext context, String name) async {
    final p = path.isEmpty ? name : '$path/$name';
    try {
      final saved = await saveFromGateway(gw, '/api/v1/files/${Uri.encodeComponent(share)}/download?${_q(p)}', name);
      if (context.mounted && saved != null) toast(context, '$name saved');
    } catch (e) {
      if (context.mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(path.isEmpty ? share : path.split('/').last),
            if (path.isNotEmpty)
              Text(
                '$share/$path',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w400),
              ),
          ],
        ),
      ),
      body: Loader<Map>(
        load: () async => await gw.get('/api/v1/files/${Uri.encodeComponent(share)}?${_q(path)}') as Map,
        builder: (context, d, reload) {
          final entries = ((d['entries'] as List?) ?? []).cast<Map>();
          if (entries.isEmpty) return const EmptyState(icon: Icons.folder_open_rounded, text: 'This folder is empty.');
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: entries.length,
              itemBuilder: (context, i) {
                final e = entries[i];
                final name = '${e['name']}';
                final dir = e['dir'] == true;
                final when = e['mtime'] is num ? DateTime.fromMillisecondsSinceEpoch(((e['mtime'] as num) * 1000).round()) : null;
                return ListTile(
                  leading: Icon(dir ? Icons.folder_rounded : _icon(name), color: dir ? Forge.ember : cs.onSurfaceVariant),
                  title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    [
                      if (!dir) _size(e['size'] as num?),
                      if (when != null) '${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}',
                    ].join(' · '),
                  ),
                  trailing: dir ? const Icon(Icons.chevron_right_rounded) : const Icon(Icons.download_rounded),
                  onTap: dir
                      ? () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FolderScreen(gw: gw, share: share, path: path.isEmpty ? name : '$path/$name'),
                          ),
                        )
                      : () => _save(context, name),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
