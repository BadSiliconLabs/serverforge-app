import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'container_screen.dart';

String bytes(num? b) {
  if (b == null) return '–';
  const u = ['B', 'KB', 'MB', 'GB', 'TB', 'PB'];
  var v = b.toDouble();
  var i = 0;
  while (v >= 1024 && i < u.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(v < 10 && i > 0 ? 1 : 0)} ${u[i]}';
}

String uptime(num? s) {
  if (s == null) return '';
  final d = s ~/ 86400, h = (s % 86400) ~/ 3600, m = (s % 3600) ~/ 60;
  return d > 0 ? '${d}d ${h}h' : (h > 0 ? '${h}h ${m}m' : '${m}m');
}

double _frac(num a, num? b) => (b == null || b == 0) ? 0 : (a / b).clamp(0, 1).toDouble();

class OverviewTab extends StatelessWidget {
  final Gateway gw;
  const OverviewTab({super.key, required this.gw});

  @override
  Widget build(BuildContext context) => Loader<Map>(
    every: const Duration(seconds: 30),
    load: () async => await gw.get('/api/v1/status') as Map,
    builder: (context, s, reload) {
      final cs = Theme.of(context).colorScheme;
      final live = (s['live'] as Map?) ?? const {};
      final problems = (((s['health'] as Map?)?['problems'] as List?) ?? const []).map((e) => '$e').toList();
      final containers = ((s['containers'] as List?) ?? const []).cast<Map>();
      final steps = ((s['pending_steps'] as List?) ?? const []).map((e) => '$e').toList();
      bool broken(Map c) => c['healthy'] == false || !'${c['status']}'.startsWith('Up');
      final down = containers.where(broken).toList();
      final updates = containers.where((c) => c['update_ready'] == true).length;
      final load = (live['load'] as List?)?.cast<num>();
      final cores = (live['ncpu'] as num?) ?? 1;
      final memTotal = live['mem_total'] as num?, diskTotal = live['disk_total'] as num?;
      final memUsed = (memTotal ?? 0) - ((live['mem_available'] as num?) ?? 0);
      final diskUsed = (diskTotal ?? 0) - ((live['disk_free'] as num?) ?? 0);
      final ok = problems.isEmpty && down.isEmpty;

      return ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        children: [
          Card.filled(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            color: ok ? cs.surfaceContainerHigh : cs.errorContainer,
            child: ListTile(
              leading: Icon(ok ? Icons.check_circle : Icons.error, color: ok ? cs.primary : cs.error),
              title: Text(ok ? 'All good' : plural(problems.length + down.length, 'problem')),
              subtitle: Text(
                ok ? [s['os'], if (live['uptime'] != null) 'up ${uptime(live['uptime'] as num)}'].whereType<Object>().join(' · ') : problems.join('\n'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: GridView.count(
              crossAxisCount: MediaQuery.sizeOf(context).width > 700 ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.75,
              children: [
                _Tile(
                  'CPU load',
                  load == null ? '–' : '${(load[0] / cores * 100).round()}%',
                  '${cores.toInt()} cores',
                  load == null ? 0 : _frac(load[0], cores),
                ),
                _Tile('Memory', bytes(memUsed), 'of ${bytes(memTotal)}', _frac(memUsed, memTotal)),
                _Tile('Disk', '${bytes(diskUsed)} used', '${bytes(live['disk_free'] as num?)} free', _frac(diskUsed, diskTotal)),
                _Tile(
                  'Apps',
                  '${containers.length - down.length} of ${containers.length}',
                  updates > 0 ? '${plural(updates, 'update')} ready' : 'running',
                  _frac(containers.length - down.length, containers.length),
                  fullIsGood: true,
                ),
              ],
            ),
          ),
          if (down.isNotEmpty)
            Section('Not running right', [
              for (final c in down)
                ListTile(
                  dense: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ContainerScreen(gw: gw, container: c),
                    ),
                  ),
                  leading: Icon(Icons.warning_amber, color: cs.error),
                  title: Text('${c['name']}'),
                  subtitle: Text('${c['status']}'),
                ),
            ]),
          if (steps.isNotEmpty)
            Section('Manual steps', [
              ListTile(
                dense: true,
                title: Text('${plural(steps.length, 'module')} left something for you to do'),
                subtitle: Text(steps.join(', ')),
                trailing: const Icon(Icons.info_outline),
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  builder: (_) => const Padding(
                    padding: EdgeInsets.fromLTRB(24, 0, 24, 32),
                    child: Text('The steps are filled in with this server\'s addresses and users. Read them on the server:\n\nsudo ./setup.sh --steps'),
                  ),
                ),
              ),
            ]),
          Card.outlined(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              shape: const Border(),
              title: Text('All apps (${containers.length})'),
              subtitle: s['last_run'] == null ? null : Text('serverforge last ran ${s['last_run']}'),
              children: [
                for (final c in containers)
                  ListTile(
                    dense: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ContainerScreen(gw: gw, container: c),
                      ),
                    ),
                    leading: Icon(Icons.circle, size: 10, color: broken(c) ? cs.error : cs.primary),
                    title: Text('${c['name']}'),
                    subtitle: Text([c['version'] ?? c['image'], c['status'], if (c['update_ready'] == true) 'update ready'].whereType<Object>().join(' · ')),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _Tile extends StatelessWidget {
  final String label, value, sub;
  final double frac;
  final bool fullIsGood; // a full bar is fine for "apps running", a warning for memory or disk
  const _Tile(this.label, this.value, this.sub, this.frac, {this.fullIsGood = false});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: t.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: t.titleLarge),
            ),
            Text(
              sub,
              style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            LinearProgressIndicator(value: frac, minHeight: 4, borderRadius: BorderRadius.circular(2), color: !fullIsGood && frac > 0.9 ? cs.error : null),
          ],
        ),
      ),
    );
  }
}
