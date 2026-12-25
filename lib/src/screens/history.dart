import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../ui.dart';

String _rate(num? b) {
  if (b == null) return '–';
  const u = ['B/s', 'KB/s', 'MB/s', 'GB/s'];
  var v = b.toDouble(), i = 0;
  while (v >= 1024 && i < u.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v < 10 && i > 0 ? v.toStringAsFixed(1) : v.round()} ${u[i]}';
}

/// The server over time: CPU, memory, disk and network, from the gateway's samples (every 5 minutes).
class HistoryScreen extends StatefulWidget {
  final Gateway gw;
  const HistoryScreen({super.key, required this.gw});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  int _hours = 24;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('History')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 6, label: Text('6 h')),
              ButtonSegment(value: 24, label: Text('Day')),
              ButtonSegment(value: 168, label: Text('Week')),
              ButtonSegment(value: 720, label: Text('Month')),
            ],
            selected: {_hours},
            onSelectionChanged: (v) => setState(() => _hours = v.first),
          ),
        ),
        Expanded(
          child: Loader<Map>(
            key: ValueKey(_hours),
            load: () async => await widget.gw.get('/api/v1/history?hours=$_hours') as Map,
            builder: (context, d, reload) {
              final pts = ((d['points'] as List?) ?? []).cast<Map>();
              if (pts.length < 2) {
                return const EmptyState(
                  icon: Icons.show_chart_rounded,
                  text: 'Not enough history yet: the server takes a sample every 5 minutes. Come back in a while.',
                );
              }
              List<double?> s(String k) => [for (final p in pts) (p[k] as num?)?.toDouble()];
              final times = [for (final p in pts) DateTime.fromMillisecondsSinceEpoch(((p['at'] as num) * 1000).round())];
              return RefreshIndicator(
                onRefresh: reload,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    _Chart(title: 'CPU', unit: '%', series: [s('cpu')], colors: const [Tokens.chartCpu], max: 100, times: times, hours: _hours),
                    _Chart(title: 'Memory', unit: '%', series: [s('mem')], colors: const [Tokens.chartMem], max: 100, times: times, hours: _hours),
                    _Chart(title: 'Disk', unit: '%', series: [s('disk')], colors: const [Tokens.chartDisk], max: 100, times: times, hours: _hours),
                    _Chart(
                      title: 'Network',
                      unit: 'rate',
                      series: [s('rx'), s('tx')],
                      colors: const [Tokens.chartNetIn, Tokens.chartNetOut],
                      legend: const ['in', 'out'],
                      times: times,
                      hours: _hours,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _Chart extends StatelessWidget {
  final String title, unit;
  final List<List<double?>> series;
  final List<Color> colors;
  final List<String>? legend;
  final double? max;
  final List<DateTime> times;
  final int hours;
  const _Chart({
    required this.title,
    required this.unit,
    required this.series,
    required this.colors,
    this.legend,
    this.max,
    required this.times,
    required this.hours,
  });

  String _fmt(double v) => unit == 'rate' ? _rate(v) : '${v.round()}$unit';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = [for (final s in series) ...s.whereType<double>()];
    final top = max ?? (all.isEmpty ? 1.0 : all.reduce((a, b) => a > b ? a : b) * 1.15).clamp(1.0, double.infinity);
    final last = series.first.lastWhere((v) => v != null, orElse: () => null);
    final peak = all.isEmpty ? null : all.reduce((a, b) => a > b ? a : b);
    String hm(DateTime t) => hours > 48 ? '${t.day}/${t.month}' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                if (legend != null)
                  for (var i = 0; i < legend!.length; i++) ...[
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: colors[i], shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text(legend![i], style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    const SizedBox(width: 10),
                  ]
                else if (last != null)
                  Text(
                    'now ${_fmt(last)}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: colors.first),
                  ),
              ],
            ),
            if (peak != null) Text('highest ${_fmt(peak)}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            const SizedBox(height: 10),
            SizedBox(
              height: 120,
              width: double.infinity,
              child: CustomPaint(
                painter: _Lines(series: series, colors: colors, top: top, grid: cs.outlineVariant),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(hm(times.first), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                Text(hm(times.last), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Lines extends CustomPainter {
  final List<List<double?>> series;
  final List<Color> colors;
  final double top;
  final Color grid;
  _Lines({required this.series, required this.colors, required this.top, required this.grid});

  @override
  void paint(Canvas canvas, Size size) {
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
    }
    for (var k = 0; k < series.length; k++) {
      final s = series[k];
      if (s.length < 2) continue;
      final line = Path(), fill = Path();
      var started = false;
      double? firstX, lastX;
      for (var i = 0; i < s.length; i++) {
        final v = s[i];
        if (v == null) continue;
        final x = size.width * i / (s.length - 1), y = size.height * (1 - (v / top).clamp(0.0, 1.0));
        if (!started) {
          line.moveTo(x, y);
          fill.moveTo(x, size.height);
          fill.lineTo(x, y);
          started = true;
          firstX = x;
        } else {
          line.lineTo(x, y);
          fill.lineTo(x, y);
        }
        lastX = x;
      }
      if (!started) continue;
      fill
        ..lineTo(lastX!, size.height)
        ..lineTo(firstX!, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            colors: [
              colors[k].withValues(alpha: series.length > 1 ? 0.12 : 0.28),
              colors[k].withValues(alpha: 0.0),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        line,
        Paint()
          ..color = colors[k]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_Lines old) => old.series != series || old.top != top;
}
