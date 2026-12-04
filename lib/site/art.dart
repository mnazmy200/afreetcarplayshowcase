// Drawn, lightweight illustrations (no image downloads). Each one animates gently and freezes on a
// representative frame when the user prefers reduced motion.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'brand.dart';
import 'features.dart';

export 'features.dart' show Art;

/// Runs a looping 0..1 clock for painters; static (t = 0.6) with reduced motion.
class Looping extends StatefulWidget {
  final Duration period;
  final Widget Function(BuildContext, double t) builder;
  const Looping({super.key, required this.period, required this.builder});

  @override
  State<Looping> createState() => _LoopingState();
}

class _LoopingState extends State<Looping> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.stop();
      _c.value = 0.6;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: AnimatedBuilder(animation: _c, builder: (c, _) => widget.builder(c, _c.value)));
}

/// The illustration for [art], filling its parent.
class ArtView extends StatelessWidget {
  final Art art;
  final IconData icon;
  const ArtView(this.art, {super.key, required this.icon});

  @override
  Widget build(BuildContext context) {
    return switch (art) {
      Art.gauge => Looping(period: const Duration(seconds: 6), builder: (_, t) => CustomPaint(painter: GaugePainter(speed: 40 + 70 * (0.5 - 0.5 * math.cos(t * 2 * math.pi))), child: const SizedBox.expand())),
      Art.wave => Looping(period: const Duration(seconds: 3), builder: (_, t) => CustomPaint(painter: WavePainter(t), child: const SizedBox.expand())),
      Art.equalizer => Looping(period: const Duration(seconds: 2), builder: (_, t) => CustomPaint(painter: EqualizerPainter(t), child: const SizedBox.expand())),
      Art.map => Looping(period: const Duration(seconds: 4), builder: (_, t) => CustomPaint(painter: MapPainter(t), child: const SizedBox.expand())),
      Art.bars => Looping(period: const Duration(seconds: 5), builder: (_, t) => CustomPaint(painter: BarsPainter(t), child: const SizedBox.expand())),
      Art.countdown => Looping(period: const Duration(seconds: 20), builder: (_, t) => CustomPaint(painter: CountdownPainter(1 - t), child: const SizedBox.expand())),
      Art.score => Looping(period: const Duration(seconds: 5), builder: (_, t) => CustomPaint(painter: ScorePainter(t), child: const SizedBox.expand())),
      Art.none => IconOrb(icon: icon),
    };
  }
}

/// A glowing icon in a glass orb - the visual for features without a screenshot.
class IconOrb extends StatelessWidget {
  final IconData icon;
  const IconOrb({super.key, required this.icon});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final d = math.min(c.maxWidth, c.maxHeight) * 0.56;
        return Center(
          child: Looping(
            period: const Duration(seconds: 6),
            builder: (_, t) {
              final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
              return Stack(alignment: Alignment.center, children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    width: d * (1 + i * 0.32 + pulse * 0.04),
                    height: d * (1 + i * 0.32 + pulse * 0.04),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Brand.neon.withValues(alpha: 0.16 - i * 0.045))),
                  ),
                Container(
                  width: d,
                  height: d,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [Brand.neon.withValues(alpha: 0.22), Brand.bg2]),
                    border: Border.all(color: Brand.neon.withValues(alpha: 0.4)),
                    boxShadow: [BoxShadow(color: Brand.neon.withValues(alpha: 0.12 + 0.1 * pulse), blurRadius: 50)],
                  ),
                  child: Icon(icon, size: d * 0.42, color: Brand.neon),
                ),
              ]);
            },
          ),
        );
      });
}

// ============================================================================ painters

final _neonStroke = Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..color = Brand.neon;

/// Speed gauge (0-200 km/h) with a glowing arc and big digits.
class GaugePainter extends CustomPainter {
  final double speed;
  final double? alertAt;
  final String unit;
  GaugePainter({required this.speed, this.alertAt, this.unit = 'km/h'});

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.min(s.width, s.height) * 0.42;
    final c = Offset(s.width / 2, s.height / 2 + r * 0.08);
    const start = math.pi * 0.75, sweep = math.pi * 1.5;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(rect, start, sweep, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.08
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.07));
    // ticks
    final tick = Paint()..color = Colors.white.withValues(alpha: 0.25)..strokeWidth = 1.5;
    for (var i = 0; i <= 20; i++) {
      final a = start + sweep * i / 20;
      final inner = r * (i % 5 == 0 ? 0.76 : 0.82);
      canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * inner, c + Offset(math.cos(a), math.sin(a)) * r * 0.86, tick);
    }
    final v = (speed / 200).clamp(0.0, 1.0);
    final over = alertAt != null && speed > alertAt!;
    final col = over ? Brand.amber : Brand.neon;
    canvas.drawArc(rect, start, sweep * v, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.08
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
      ..color = col.withValues(alpha: 0.6));
    canvas.drawArc(rect, start, sweep * v, false, _neonStroke
      ..strokeWidth = r * 0.06
      ..color = col);
    if (alertAt != null) {
      final a = start + sweep * (alertAt! / 200);
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r, r * 0.04, Paint()..color = Brand.amber);
    }
    final tp = TextPainter(
      text: TextSpan(text: speed.round().toString(), style: TextStyle(fontSize: r * 0.62, fontWeight: FontWeight.w800, color: Brand.text, fontFamily: 'Inter', letterSpacing: -2)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height * 0.62));
    final up = TextPainter(
      text: TextSpan(text: unit, style: TextStyle(fontSize: r * 0.14, color: Brand.text2, fontFamily: 'Inter', letterSpacing: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    up.paint(canvas, c + Offset(-up.width / 2, tp.height * 0.42));
  }

  @override
  bool shouldRepaint(GaugePainter o) => o.speed != speed || o.alertAt != alertAt;
}

/// Voice waveform.
class WavePainter extends CustomPainter {
  final double t;
  WavePainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final mid = s.height / 2;
    for (var layer = 0; layer < 3; layer++) {
      final path = Path();
      final amp = s.height * (0.22 - layer * 0.06);
      for (var x = 0.0; x <= s.width; x += 3) {
        final n = x / s.width;
        final env = math.sin(n * math.pi);
        final y = mid + amp * env * math.sin(n * 14 + t * 2 * math.pi * (1 + layer * 0.3) + layer) * (0.6 + 0.4 * math.sin(t * 2 * math.pi + n * 6));
        x == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = layer == 0 ? 2.6 : 1.4
        ..color = Brand.neon.withValues(alpha: 0.9 - layer * 0.3));
    }
  }

  @override
  bool shouldRepaint(WavePainter o) => o.t != t;
}

/// Audio equalizer bars.
class EqualizerPainter extends CustomPainter {
  final double t;
  final bool playing;
  EqualizerPainter(this.t, {this.playing = true});

  @override
  void paint(Canvas canvas, Size s) {
    const n = 24;
    final bw = s.width / (n * 1.6);
    for (var i = 0; i < n; i++) {
      final ph = i * 0.7;
      final h = playing ? (0.18 + 0.7 * (0.5 + 0.5 * math.sin(t * 2 * math.pi * 2 + ph)) * (0.5 + 0.5 * math.sin(i * 0.9 + t * 6))) : 0.08;
      final bh = s.height * 0.7 * h;
      final x = (s.width - n * bw * 1.6) / 2 + i * bw * 1.6;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, (s.height - bh) / 2, bw, bh), Radius.circular(bw / 2));
      canvas.drawRRect(r, Paint()..shader = Brand.neonGradient.createShader(r.outerRect));
    }
  }

  @override
  bool shouldRepaint(EqualizerPainter o) => o.t != t || o.playing != playing;
}

/// Stylised map with a pulsing parked-car pin.
class MapPainter extends CustomPainter {
  final double t;
  MapPainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final grid = Paint()..color = Colors.white.withValues(alpha: 0.05)..strokeWidth = 1;
    for (var x = 0.0; x < s.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), grid);
    }
    for (var y = 0.0; y < s.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), grid);
    }
    final road = Paint()..color = Colors.white.withValues(alpha: 0.10)..strokeWidth = 14..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, s.height * 0.62), Offset(s.width, s.height * 0.48), road);
    canvas.drawLine(Offset(s.width * 0.34, 0), Offset(s.width * 0.42, s.height), road);
    final pin = Offset(s.width * 0.62, s.height * 0.42);
    final me = Offset(s.width * 0.22, s.height * 0.78);
    // dashed route
    final route = Paint()..color = Brand.neon.withValues(alpha: 0.8)..strokeWidth = 2.5;
    for (var i = 0; i < 14; i += 2) {
      canvas.drawLine(Offset.lerp(me, pin, i / 14)!, Offset.lerp(me, pin, (i + 1) / 14)!, route);
    }
    canvas.drawCircle(me, 6, Paint()..color = Colors.white);
    for (var k = 0; k < 2; k++) {
      final p = (t + k * 0.5) % 1;
      canvas.drawCircle(pin, 10 + 40 * p, Paint()..color = Brand.neon.withValues(alpha: 0.35 * (1 - p)));
    }
    canvas.drawCircle(pin, 16, Paint()..color = Brand.neon);
    final tp = TextPainter(text: const TextSpan(text: 'P', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF02140A), fontFamily: 'Inter')), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, pin - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(MapPainter o) => o.t != t;
}

/// Consumption bars (sample values) for the fuel tracker.
class BarsPainter extends CustomPainter {
  final double t;
  BarsPainter(this.t);
  static const _v = [0.62, 0.55, 0.7, 0.5, 0.46, 0.52, 0.42];

  @override
  void paint(Canvas canvas, Size s) {
    final grow = Curves.easeOutCubic.transform((t * 2.5).clamp(0.0, 1.0));
    final n = _v.length;
    final gap = s.width * 0.04;
    final bw = (s.width * 0.8 - gap * (n - 1)) / n;
    for (var i = 0; i < n; i++) {
      final h = s.height * 0.62 * _v[i] * grow;
      final x = s.width * 0.1 + i * (bw + gap);
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, s.height * 0.82 - h, bw, h), const Radius.circular(6));
      canvas.drawRRect(r, Paint()..color = i == n - 1 ? Brand.neon : Colors.white.withValues(alpha: 0.12));
    }
    canvas.drawLine(Offset(s.width * 0.08, s.height * 0.82), Offset(s.width * 0.92, s.height * 0.82), Paint()..color = Brand.stroke);
  }

  @override
  bool shouldRepaint(BarsPainter o) => o.t != t;
}

/// SOS countdown ring; [left] is 1..0.
class CountdownPainter extends CustomPainter {
  final double left;
  final String? label;
  final Color color;
  CountdownPainter(this.left, {this.label, this.color = Brand.amber});

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.min(s.width, s.height) * 0.36;
    final c = s.center(Offset.zero);
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = r * 0.09..color = Colors.white.withValues(alpha: 0.07));
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * left, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.09
      ..strokeCap = StrokeCap.round
      ..color = color);
    final tp = TextPainter(
      text: TextSpan(text: label ?? (left * 20).ceil().toString(), style: TextStyle(fontSize: r * 0.7, fontWeight: FontWeight.w800, color: Brand.text, fontFamily: 'Inter')),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(CountdownPainter o) => o.left != left || o.label != label;
}

/// Drive smoothness ring + event ticks (sample report).
class ScorePainter extends CustomPainter {
  final double t;
  ScorePainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.min(s.width, s.height) * 0.34;
    final c = s.center(Offset.zero);
    final v = 0.86 * Curves.easeOutCubic.transform((t * 2).clamp(0.0, 1.0));
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = r * 0.1..color = Colors.white.withValues(alpha: 0.07));
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * v, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.1
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(colors: const [Brand.neonDeep, Brand.neon, Brand.neonSoft], transform: const GradientRotation(-math.pi / 2)).createShader(Rect.fromCircle(center: c, radius: r)));
    final tp = TextPainter(
      text: TextSpan(text: (v * 100).round().toString(), style: TextStyle(fontSize: r * 0.62, fontWeight: FontWeight.w800, color: Brand.text, fontFamily: 'Inter')),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    // orbiting sensor dots
    for (var i = 0; i < 3; i++) {
      final a = t * 2 * math.pi + i * 2.1;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r * 1.35, 4, Paint()..color = Brand.neon.withValues(alpha: 0.7 - i * 0.2));
    }
  }

  @override
  bool shouldRepaint(ScorePainter o) => o.t != t;
}
