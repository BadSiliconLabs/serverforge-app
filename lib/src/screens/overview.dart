import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'container_screen.dart';
import 'history.dart';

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
      final t = Theme.of(context).textTheme;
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
      void open(Map c) => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ContainerScreen(gw: gw, container: c),
        ),
      );

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _Hero(
            ok: ok,
            title: ok ? 'All good' : plural(problems.length + down.length, 'problem'),
            lines: ok
                ? [if (s['os'] != null) '${s['os']}', if (live['uptime'] != null) 'up ${uptime(live['uptime'] as num)}']
                : [...problems, for (final c in down) '${c['name']}: ${c['status']}'],
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 20, 8, 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Ring(
                        value: load == null ? 0 : _frac(load[0], cores),
                        center: load == null ? '–' : '${(load[0] / cores * 100).round()}%',
                        label: 'CPU',
                        sub: '${cores.toInt()} cores',
                      ),
                      Ring(value: _frac(memUsed, memTotal), center: '${(_frac(memUsed, memTotal) * 100).round()}%', label: 'Memory', sub: bytes(memUsed)),
                      Ring(
                        value: _frac(diskUsed, diskTotal),
                        center: '${(_frac(diskUsed, diskTotal) * 100).round()}%',
                        label: 'Disk',
                        sub: '${bytes(live['disk_free'] as num?)} free',
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: [
                        Icon(Icons.view_in_ar_rounded, color: down.isEmpty ? Forge.ok : Forge.bad, size: 22),
                        const SizedBox(width: 10),
                        Expanded(child: Text('${containers.length - down.length} of ${plural(containers.length, 'app')} running', style: t.titleSmall)),
                        if (updates > 0) _Pill('${plural(updates, 'update')} ready', cs.primary),
                      ],
                    ),
                  ),
                  if (s['gpu'] is Map) ...[const SizedBox(height: 8), _GpuRow(s['gpu'] as Map)],
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Material(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HistoryScreen(gw: gw))),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Icon(Icons.show_chart_rounded, color: cs.primary, size: 22),
                              const SizedBox(width: 10),
                              Expanded(child: Text('History', style: t.titleSmall)),
                              Text('6 h to a month', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                              const SizedBox(width: 4),
                              Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (steps.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                leading: Bubble(Icons.checklist_rounded, Forge.emberDeep, size: 40),
                title: Text('${plural(steps.length, 'module')} left something for you', style: t.titleSmall),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(steps.join(' · '), style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (_) => const Padding(
                    padding: EdgeInsets.fromLTRB(24, 0, 24, 32),
                    child: Text('The steps are filled in with this server\'s addresses and users. Read them on the server:\n\nsudo ./setup.sh --steps'),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Row(
              children: [
                Text('Apps', style: t.titleMedium),
                const Spacer(),
                if (s['last_run'] != null) Text('serverforge ran ${s['last_run']}', style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final c in [...down, ...containers.where((c) => !broken(c))])
                  ListTile(
                    dense: true,
                    leading: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: broken(c) ? Forge.bad : Forge.ok,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: (broken(c) ? Forge.bad : Forge.ok).withValues(alpha: 0.5), blurRadius: 6)],
                      ),
                    ),
                    title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([c['version'] ?? c['image'], c['status']].whereType<Object>().join(' · ')),
                    trailing: c['update_ready'] == true ? _Pill('update', cs.primary) : const Icon(Icons.chevron_right, size: 20),
                    onTap: () => open(c),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// The state of the server at a glance: an ember glow when all is well, red when it is not.
class _Hero extends StatelessWidget {
  final bool ok;
  final String title;
  final List<String> lines;
  const _Hero({required this.ok, required this.title, required this.lines});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = ok ? Forge.ember : Forge.bad;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? [Color.lerp(cs.surfaceContainerHigh, accent, 0.28)!, cs.surfaceContainer]
              : [Color.lerp(Colors.white, accent, 0.22)!, cs.surfaceContainerLowest],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -14,
            top: 16,
            child: Opacity(opacity: dark ? 0.16 : 0.24, child: const AnvilMark(width: 120)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: ok ? Forge.ok : Forge.bad,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: (ok ? Forge.ok : Forge.bad).withValues(alpha: 0.6), blurRadius: 10)],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      ok ? 'HEALTHY' : 'NEEDS ATTENTION',
                      style: Forge.head(12, weight: FontWeight.w700, spacing: 1.6, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(title, style: Forge.head(32, weight: FontWeight.w700)),
                const SizedBox(height: 6),
                for (final l in lines.take(6)) Text(l, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill(this.text, this.color);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(99)),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}

/// The GPU the gpu module set up, and how busy it is now (the busiest engine; video is the transcoding engine).
class _GpuRow extends StatelessWidget {
  final Map g;
  const _GpuRow(this.g);

  static String short(String m) {
    final b = RegExp(r'\[(.+)\]').firstMatch(m);
    return (b?.group(1) ?? m).replaceAll(RegExp(r'^(Intel Corporation|NVIDIA Corporation|Advanced Micro Devices, Inc\.)\s*'), '');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, t = Theme.of(context).textTheme;
    final busy = (g['busy'] as num?)?.toDouble(), video = (g['video'] as num?)?.toDouble(), temp = g['temp_c'] as num?;
    final how = '${g['method'] ?? ''}'.toUpperCase();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(Icons.memory_rounded, color: g['reboot_pending'] == true ? Forge.warn : cs.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(short('${g['model'] ?? 'GPU'}'), style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                  g['reboot_pending'] == true
                      ? 'reboot once to finish its setup'
                      : [if (how.isNotEmpty) how, if (video != null) 'video ${video.round()}%', if (temp != null) '${temp.round()}°C'].join(' · '),
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (busy != null) _Pill('${busy.round()}% busy', busy >= 90 ? Forge.warn : cs.primary),
        ],
      ),
    );
  }
}
