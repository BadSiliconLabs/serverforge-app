import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';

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
  if (s == null) return '–';
  final d = s ~/ 86400, h = (s % 86400) ~/ 3600, m = (s % 3600) ~/ 60;
  return d > 0 ? '${d}d ${h}h' : (h > 0 ? '${h}h ${m}m' : '${m}m');
}

class OverviewTab extends StatelessWidget {
  final Gateway gw;
  const OverviewTab({super.key, required this.gw});

  @override
  Widget build(BuildContext context) => Loader<Map>(
        load: () async => await gw.get('/api/v1/status') as Map,
        builder: (context, s, reload) {
          final cs = Theme.of(context).colorScheme;
          final live = (s['live'] as Map?) ?? {};
          final health = (s['health'] as Map?) ?? {};
          final problems = ((health['problems'] as List?) ?? []).cast<Object?>();
          final containers = ((s['containers'] as List?) ?? []).cast<Map>();
          final steps = ((s['pending_steps'] as List?) ?? []);
          final memUsed = (live['mem_total'] ?? 0) - (live['mem_available'] ?? 0);
          final diskUsed = (live['disk_total'] ?? 0) - (live['disk_free'] ?? 0);
          double frac(num a, num? b) => (b == null || b == 0) ? 0 : (a / b).clamp(0, 1).toDouble();
          final load = (live['load'] as List?)?.cast<num>();
          final ncpu = live['ncpu'] as num? ?? 1;
          final unhealthy = containers.where((c) => c['healthy'] == false || !(c['status'] as String? ?? '').startsWith('Up')).toList();
          final updates = containers.where((c) => c['update_ready'] == true).length;
          return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            Card.filled(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              color: problems.isEmpty ? cs.primaryContainer : cs.errorContainer,
              child: ListTile(
                leading: Icon(problems.isEmpty ? Icons.check_circle_outline : Icons.error_outline),
                title: Text(problems.isEmpty ? 'All good' : '${problems.length} problem${problems.length == 1 ? '' : 's'}'),
                subtitle: Text(problems.isEmpty ? '${s['os'] ?? ''} · up ${uptime(live['uptime'] as num?)}' : problems.map((p) => '• $p').join('\n')),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.9,
                children: [
                  _Tile('CPU', load == null ? '–' : '${(load[0] / ncpu * 100).clamp(0, 999).round()}%', 'load ${load?.map((e) => e.toStringAsFixed(2)).join(' ') ?? '–'}', load == null ? 0 : frac(load[0], ncpu)),
                  _Tile('Memory', bytes(memUsed), 'of ${bytes(live['mem_total'] as num?)}', frac(memUsed, live['mem_total'] as num?)),
                  _Tile('Disk', bytes(diskUsed), '${bytes(live['disk_free'] as num?)} free', frac(diskUsed, live['disk_total'] as num?)),
                  _Tile('Apps', '${containers.length - unhealthy.length}/${containers.length}', updates > 0 ? '$updates update${updates == 1 ? '' : 's'} ready' : 'running', frac(containers.length - unhealthy.length, containers.isEmpty ? 1 : containers.length)),
                ],
              ),
            ),
            if (unhealthy.isNotEmpty)
              Section('Not running right', [
                for (final c in unhealthy) ListTile(dense: true, leading: Icon(Icons.warning_amber, color: cs.error), title: Text('${c['name']}'), subtitle: Text('${c['status']}')),
              ]),
            if (steps.isNotEmpty)
              Section('Manual steps waiting', [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Wrap(spacing: 8, runSpacing: 4, children: [for (final st in steps) Chip(label: Text('$st'))]),
                ),
                const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text('On the server: sudo ./setup.sh --steps')),
              ]),
            Section('Containers', [
              for (final c in containers)
                ListTile(
                  dense: true,
                  leading: Icon(c['healthy'] == false ? Icons.error_outline : Icons.circle, size: 12, color: c['healthy'] == false ? cs.error : Colors.green),
                  title: Text('${c['name']}'),
                  subtitle: Text('${c['version'] ?? c['image'] ?? ''} · ${c['status']}${c['update_ready'] == true ? ' · update ready' : ''}'),
                ),
            ]),
            if (s['last_run'] != null) Padding(padding: const EdgeInsets.all(16), child: Text('Last serverforge run: ${s['last_run']}', textAlign: TextAlign.center)),
          ]);
        },
      );
}

class _Tile extends StatelessWidget {
  final String label, value, sub;
  final double frac;
  const _Tile(this.label, this.value, this.sub, this.frac);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: t.labelMedium),
          Text(value, style: t.titleLarge),
          Text(sub, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          LinearProgressIndicator(value: frac, borderRadius: BorderRadius.circular(4)),
        ]),
      ),
    );
  }
}
