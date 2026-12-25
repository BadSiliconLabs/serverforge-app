import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// A ring gauge: the value as an arc, a label inside.
class Ring extends StatelessWidget {
  final double value; // 0..1
  final String center, label;
  final String? sub;
  final Color? color;
  final double size;
  const Ring({super.key, required this.value, required this.center, required this.label, this.sub, this.color, this.size = 92});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = color ?? (value >= 0.9 ? Forge.bad : (value >= 0.75 ? Forge.warn : cs.primary)); // as the dashboard's rings
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0, 1)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => CustomPaint(
              painter: _RingPainter(v, c, cs.surfaceContainerHighest),
              child: Center(
                child: Text(center, style: Forge.head(size * 0.22, weight: FontWeight.w700)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        if (sub != null) Text(sub!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  final double v;
  final Color color, track;
  _RingPainter(this.v, this.color, this.track);
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.1;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    const start = math.pi * 0.75, sweep = math.pi * 1.5; // an open ring, like a gauge
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, start, sweep, false, p..color = track);
    if (v > 0) {
      p.shader = SweepGradient(
        startAngle: start,
        endAngle: start + sweep,
        colors: [Color.lerp(color, Colors.white, 0.18)!.withValues(alpha: 0.8), color],
        transform: const GradientRotation(0),
      ).createShader(rect);
      canvas.drawArc(r, start, sweep * v, false, p);
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.color != color || o.track != track;
}

/// A round, tinted icon (app tiles, list leads).
class Bubble extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const Bubble(this.icon, this.color, {super.key, this.size = 48});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [color.withValues(alpha: 0.95), Color.lerp(color, Colors.black, 0.25)!],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(size * 0.32),
      boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))],
    ),
    child: Icon(icon, color: Colors.white, size: size * 0.52),
  );
}

/// The anvil, in the ember gradient.
class AnvilMark extends StatelessWidget {
  final double width;
  const AnvilMark({super.key, this.width = 72});
  @override
  Widget build(BuildContext context) => Image.asset('assets/anvil.png', width: width); // the glow is baked in
}

/// The one big action of a screen: the ember gradient with a soft glow.
class GlowButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  const GlowButton({super.key, required this.onPressed, required this.child});
  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: const Duration(milliseconds: 200),
    opacity: onPressed == null ? 0.7 : 1,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: Forge.glow,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Forge.ember.withValues(alpha: 0.4), blurRadius: 22, offset: const Offset(0, 8))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 56,
            child: Center(
              child: DefaultTextStyle.merge(
                style: Forge.head(17, weight: FontWeight.w700, color: Tokens.emberInk),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A row that opens something: a small coloured tile, a title and a line, a chevron.
class NavTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool chevron;
  const NavTile({super.key, required this.icon, required this.color, required this.title, this.subtitle, this.onTap, this.chevron = true});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Bubble(icon, color, size: 40),
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      subtitle: subtitle == null ? null : Text(subtitle!, style: TextStyle(color: cs.onSurfaceVariant)),
      trailing: chevron ? Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant) : null,
      onTap: onTap,
    );
  }
}
