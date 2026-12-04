// On-device intelligence: voice assistant, Drive Intelligence and crash detection.
// Honest framing: these are deterministic, on-device algorithms - the app uses no cloud AI.
import 'dart:async';

import 'package:flutter/material.dart';

import '../art.dart';
import '../brand.dart';
import '../i18n.dart';
import '../widgets.dart';

/// Real phrases the app's command parser understands (VoiceCommandParser / FuelVoice).
const _phrases = [
  ('شغّل راديو', Icons.radio_rounded),
  ('Where is my car?', Icons.local_parking_rounded),
  ('سجل تفويلة', Icons.local_gas_station_rounded),
  ('What can you do?', Icons.help_outline_rounded),
  ('العربية فين؟', Icons.local_parking_rounded),
  ('Fuel consumption', Icons.insights_rounded),
];

class IntelligenceSection extends StatelessWidget {
  const IntelligenceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 960;
    return Stack(clipBehavior: Clip.none, children: [
      const PositionedDirectional(end: -200, top: 120, child: Glow(size: 700, opacity: 0.08)),
      Section(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Reveal(child: Heading(kicker: s['in_kicker'], title: s['in_title'], sub: s['in_sub'], center: true)),
          const SizedBox(height: 72),
          // ---- act 1: voice
          Reveal(
            child: _Act(
              wide: wide,
              kicker: s['in_voice_k'],
              title: s['in_voice_t'],
              body: s['in_voice_d'],
              note: s['in_voice_note'],
              visual: const _VoiceVisual(),
            ),
          ),
          const SizedBox(height: 56),
          // ---- act 2: drive intelligence
          Reveal(
            child: _Act(
              wide: wide,
              flip: true,
              kicker: s['in_drive_k'],
              title: s['in_drive_t'],
              body: s['in_drive_d'],
              note: s['in_e_note'],
              extra: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final k in ['in_e_1', 'in_e_2', 'in_e_3', 'in_e_4']) Pill(s[k], color: Brand.text2, icon: Icons.check_rounded),
              ]),
              visual: const _Pipeline(),
              narrowHeight: 430,
            ),
          ),
          const SizedBox(height: 56),
          // ---- act 3: crash detection
          Reveal(
            child: _Act(
              wide: wide,
              kicker: s['in_crash_k'],
              title: s['in_crash_t'],
              body: s['in_crash_d'],
              visual: const _CrashVisual(),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _Act extends StatelessWidget {
  final bool wide, flip;
  final String kicker, title, body;
  final String? note;
  final Widget? extra;
  final Widget visual;
  final double? narrowHeight;
  const _Act({required this.wide, required this.kicker, required this.title, required this.body, required this.visual, this.note, this.extra, this.flip = false, this.narrowHeight});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Kicker(kicker),
      const SizedBox(height: 16),
      Text(title, style: TextStyle(fontSize: w < 640 ? 28 : 40, height: 1.12, fontWeight: FontWeight.w800, letterSpacing: -1, color: Brand.text)),
      const SizedBox(height: 16),
      Text(body, style: const TextStyle(fontSize: 16.5, height: 1.65, color: Brand.text2)),
      if (extra != null) ...[const SizedBox(height: 20), extra!],
      if (note != null) ...[
        const SizedBox(height: 18),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.lock_outline_rounded, size: 15, color: Brand.text3)),
          const SizedBox(width: 8),
          Expanded(child: Text(note!, style: const TextStyle(fontSize: 13, height: 1.5, color: Brand.text3))),
        ]),
      ],
    ]);
    final vis = SizedBox(height: wide ? 400 : (narrowHeight ?? 300), child: visual);
    if (!wide) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [vis, const SizedBox(height: 28), copy]);
    final children = [Expanded(child: copy), const SizedBox(width: 64), Expanded(child: vis)];
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: flip ? children.reversed.toList() : children);
  }
}

// ---- voice: waveform + cycling real commands

class _VoiceVisual extends StatefulWidget {
  const _VoiceVisual();

  @override
  State<_VoiceVisual> createState() => _VoiceVisualState();
}

class _VoiceVisualState extends State<_VoiceVisual> {
  int _i = 0;
  Timer? _t;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _t?.cancel();
    if (!reduceMotion(context)) _t = Timer.periodic(const Duration(milliseconds: 2600), (_) => setState(() => _i = (_i + 1) % _phrases.length));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (phrase, icon) = _phrases[_i];
    final ar = RegExp(r'[؀-ۿ]').hasMatch(phrase);
    return Glass(
      radius: 28,
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        Expanded(child: ArtView(Art.wave, icon: Icons.mic_rounded)),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(a), child: c)),
          child: Row(
            key: ValueKey(_i),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: Colors.white.withValues(alpha: 0.06), border: Border.all(color: Brand.stroke)),
                  child: Text('“$phrase”',
                      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Brand.text, fontFamily: ar ? 'Cairo' : 'Inter')),
                ),
              ),
              const SizedBox(width: 12),
              const Icon(Icons.arrow_forward_rounded, color: Brand.text3, size: 18),
              const SizedBox(width: 12),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Brand.neon.withValues(alpha: 0.14)),
                child: Icon(icon, color: Brand.neon, size: 22),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: Brand.neonGradient, boxShadow: [BoxShadow(color: Brand.neon.withValues(alpha: 0.4), blurRadius: 28)]),
          child: const Icon(Icons.mic_rounded, color: Color(0xFF02140A), size: 28),
        ),
      ]),
    );
  }
}

// ---- drive intelligence: sensors -> on-device analysis -> report

class _Pipeline extends StatelessWidget {
  const _Pipeline();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    Widget node(IconData icon, String label, {bool hi = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: hi ? Brand.neon.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.04),
            border: Border.all(color: hi ? Brand.neon.withValues(alpha: 0.55) : Brand.stroke),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 17, color: hi ? Brand.neon : Brand.text2),
            const SizedBox(width: 8),
            Flexible(child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: hi ? Brand.text : Brand.text2))),
          ]),
        );
    return Glass(
      radius: 28,
      padding: const EdgeInsets.all(22),
      child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          node(Icons.gps_fixed_rounded, s['in_p_gps']),
          node(Icons.vibration_rounded, s['in_p_motion']),
          node(Icons.compress_rounded, s['in_p_baro']),
        ]),
        const _Flow(),
        Center(child: node(Icons.memory_rounded, s['in_p_core'], hi: true)),
        const _Flow(),
        Expanded(
          child: Row(children: [
            Expanded(child: ArtView(Art.score, icon: Icons.insights_rounded)),
            Expanded(child: Center(child: node(Icons.assignment_turned_in_rounded, s['in_p_out']))),
          ]),
        ),
      ]),
    );
  }
}

class _Flow extends StatelessWidget {
  const _Flow();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 30,
        child: Looping(
          period: const Duration(milliseconds: 1400),
          builder: (_, t) => CustomPaint(painter: _FlowPainter(t)),
        ),
      );
}

class _FlowPainter extends CustomPainter {
  final double t;
  _FlowPainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final x = s.width / 2;
    canvas.drawLine(Offset(x, 2), Offset(x, s.height - 2), Paint()..color = Brand.stroke..strokeWidth = 1.5);
    canvas.drawCircle(Offset(x, 2 + (s.height - 4) * t), 3, Paint()..color = Brand.neon);
  }

  @override
  bool shouldRepaint(_FlowPainter o) => o.t != t;
}

// ---- crash detection: impact + second signal

class _CrashVisual extends StatelessWidget {
  const _CrashVisual();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final labels = [s['in_g'], s['in_gps_speed'], s['in_veto'], s['in_confirm']];
    return Glass(
      radius: 28,
      padding: const EdgeInsets.all(22),
      child: Looping(period: const Duration(seconds: 4), builder: (_, t) => CustomPaint(painter: _ImpactPainter(t, labels), child: const SizedBox.expand())),
    );
  }
}

/// A sample accelerometer trace: a pothole spike (short, vetoed) then a crash pulse (long) + speed drop.
class _ImpactPainter extends CustomPainter {
  final double t;
  final List<String> labels;
  _ImpactPainter(this.t, this.labels);

  double _g(double x) {
    double bump(double c, double w, double h) {
      final d = (x - c) / w;
      return h * (1 / (1 + d * d * 40));
    }

    return 1 + bump(0.28, 0.006, 2.6) + bump(0.66, 0.035, 4.2);
  }

  @override
  void paint(Canvas canvas, Size s) {
    final h = s.height * 0.58;
    final top = s.height * 0.08;
    double y(double g) => top + h - (g / 5.5) * h;
    // threshold
    final thY = y(3.2);
    for (var x = 0.0; x < s.width; x += 10) {
      canvas.drawLine(Offset(x, thY), Offset(x + 5, thY), Paint()..color = Brand.amber.withValues(alpha: 0.5)..strokeWidth = 1);
    }
    // accel trace up to t
    final p = Path();
    final n = (s.width * t).clamp(1.0, s.width);
    for (var x = 0.0; x <= n; x += 2) {
      final g = _g(x / s.width) + 0.08 * ((x * 7919) % 13 / 13 - 0.5);
      x == 0 ? p.moveTo(x, y(g)) : p.lineTo(x, y(g));
    }
    canvas.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Brand.neon);
    // speed (bottom lane)
    final sp = Path();
    final laneTop = s.height * 0.74, laneH = s.height * 0.2;
    for (var x = 0.0; x <= n; x += 2) {
      final u = x / s.width;
      final v = u < 0.66 ? 0.85 : (0.85 * (1 - ((u - 0.66) / 0.1).clamp(0.0, 1.0)));
      final yy = laneTop + laneH * (1 - v);
      x == 0 ? sp.moveTo(x, yy) : sp.lineTo(x, yy);
    }
    canvas.drawPath(sp, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Brand.text2);
    void label(String text, Offset at, Color c, {double? maxWidth}) {
      final ar = RegExp(r'[؀-ۿ]').hasMatch(text);
      final tp = TextPainter(
        text: TextSpan(text: text, style: TextStyle(fontSize: 11, height: 1.3, color: c, fontWeight: FontWeight.w600, fontFamily: ar ? 'Cairo' : 'Inter', fontFamilyFallback: const ['Cairo'])),
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        maxLines: 3,
      )..layout(maxWidth: maxWidth ?? s.width);
      tp.paint(canvas, at);
    }

    label(labels[0], Offset(0, top - 6), Brand.text3);
    label(labels[1], Offset(0, laneTop - 18), Brand.text3);
    if (t > 0.3) label(labels[2], Offset(s.width * 0.3 + 6, y(4.6)), Brand.text3, maxWidth: s.width * 0.3);
    if (t > 0.78) label(labels[3], Offset(s.width * 0.72, y(5.3)), Brand.amber, maxWidth: s.width * 0.28);
  }

  @override
  bool shouldRepaint(_ImpactPainter o) => o.t != t;
}
