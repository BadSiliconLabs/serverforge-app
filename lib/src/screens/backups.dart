import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'backup_target.dart';
import 'overview.dart' show bytes;

/// The backups: how the last run went, where they go (this machine or somewhere else), what the repository holds,
/// when the next run is; and, while they stay on this machine, why a copy elsewhere matters and what it costs.
class BackupsScreen extends StatelessWidget {
  final Gateway gw;
  const BackupsScreen({super.key, required this.gw});

  // what an off-site copy of this size costs a month (the price per TB, as listed when this was written)
  static const _b2PerTb = 6.0; // Backblaze B2, US$ per TB a month

  static String _ago(String? iso) {
    final t = iso == null ? null : DateTime.tryParse(iso);
    if (t == null) return 'never';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 48) return '${d.inHours} h ago';
    return '${d.inDays} days ago';
  }

  static String _kind(String? k) => switch (k) {
    'sftp' => 'a server over SFTP',
    's3' => 'S3 storage',
    'b2' => 'Backblaze B2',
    'rest' => 'a restic REST server',
    'rclone' => 'rclone',
    'azure' => 'Azure storage',
    'gs' => 'Google Cloud Storage',
    'swift' => 'OpenStack Swift',
    _ => 'this machine',
  };

  Future<void> _target(BuildContext context, Future<void> Function() reload) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => BackupTargetScreen(gw: gw)));
    await reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Backups')),
    body: Loader<Map>(
      load: () async => await gw.get('/api/v1/backups') as Map,
      builder: (context, d, reload) {
        final cs = Theme.of(context).colorScheme;
        if (d['configured'] != true) {
          return const EmptyState(
            icon: Icons.backup_outlined,
            text:
                'No backups on this server yet. Add the backup module to MODULES (Server > settings) and apply: '
                'everything important gets an encrypted copy every night.',
          );
        }
        final st = (d['status'] as Map?) ?? const {};
        final failed = d['result'] != null && d['result'] != 'success';
        final ok = !failed && st['ok'] != false;
        final size = (st['size'] as num?)?.toDouble();
        final offsite = d['offsite'] == true;
        final tb = size == null ? null : size / 1e12;
        final cost = tb == null ? null : (tb * _b2PerTb).clamp(0.01, double.infinity);
        Widget fact(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              SizedBox(
                width: 120,
                child: Text(k, style: TextStyle(color: cs.onSurfaceVariant)),
              ),
              Expanded(
                child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        );
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(ok ? Icons.verified_rounded : Icons.error_rounded, color: ok ? Forge.ok : Forge.bad, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              ok ? 'Last backup ${_ago(st['last'] as String?)}' : 'The last backup failed',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                        ],
                      ),
                      if (failed)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${d['last_run'] ?? ''}: ${d['result']}. On the server: journalctl -u serverforge-backup',
                            style: mono.copyWith(fontSize: 12),
                          ),
                        ),
                      const SizedBox(height: 12),
                      fact('Where', offsite ? '${_kind(d['kind'] as String?)}: ${d['where'] ?? ''}' : 'this machine (${d['where'] ?? ''})'),
                      fact('Size', size == null ? '–' : bytes(size)),
                      fact('Snapshots', '${st['snapshots'] ?? '–'} (each night, kept by day, week and month)'),
                      fact('Next', '${d['next_run'] ?? '–'}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (offsite)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _target(context, reload),
                    icon: const Icon(Icons.edit_location_alt_rounded),
                    label: const Text('Send them somewhere else'),
                  ),
                ),
              if (!offsite)
                Card(
                  color: Forge.ember.withValues(alpha: 0.10),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.local_fire_department_rounded, color: Forge.ember),
                            const SizedBox(width: 10),
                            Expanded(child: Text('Only on this machine', style: Theme.of(context).textTheme.titleMedium)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'A fire, a theft, or the disk dying takes the backups with it. A copy somewhere else (an online storage, '
                          'or a friend\'s server) keeps it safe; it is encrypted before it leaves, so nobody there can read it.',
                        ),
                        if (cost != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            'For ${bytes(size)}: about US\$${cost.toStringAsFixed(cost < 1 ? 2 : 0)} a month at Backblaze B2 '
                            '(US\$${_b2PerTb.toStringAsFixed(0)} per TB a month; check their price). A friend\'s server over SFTP costs nothing.',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => _target(context, reload),
                          icon: const Icon(Icons.cloud_upload_rounded),
                          label: const Text('Set up a copy elsewhere'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
