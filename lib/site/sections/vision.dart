// Vision: why AFREET DRIVE exists + four pillars + verified numbers.
import 'package:flutter/material.dart';

import '../brand.dart';
import '../i18n.dart';
import '../widgets.dart';

class VisionSection extends StatelessWidget {
  const VisionSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final cols = w >= 1024 ? 4 : (w >= 640 ? 2 : 1);
    const pillars = [
      (Icons.graphic_eq_rounded, 'vis_1'),
      (Icons.auto_awesome_rounded, 'vis_2'),
      (Icons.shield_moon_rounded, 'vis_3'),
      (Icons.bolt_rounded, 'vis_4'),
    ];
    return Section(
      top: 140,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['vis_kicker'], title: s['vis_title'], sub: s['vis_body'], center: true)),
        const SizedBox(height: 64),
        LayoutBuilder(builder: (_, c) {
          const gap = 16.0;
          final cw = (c.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final (i, (icon, k)) in pillars.indexed)
              SizedBox(
                width: cw,
                child: Reveal(
                  delay: Duration(milliseconds: 90 * i),
                  child: _Pillar(icon: icon, title: s['${k}_t'], body: s['${k}_d']),
                ),
              ),
          ]);
        }),
        const SizedBox(height: 72),
        const Reveal(child: _Stats()),
      ]),
    );
  }
}

class _Pillar extends StatefulWidget {
  final IconData icon;
  final String title, body;
  const _Pillar({required this.icon, required this.title, required this.body});

  @override
  State<_Pillar> createState() => _PillarState();
}

class _PillarState extends State<_Pillar> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          transform: Matrix4.translationValues(0, _hover ? -4 : 0, 0),
          child: Glass(
            border: _hover ? Brand.neon.withValues(alpha: 0.35) : null,
            padding: const EdgeInsets.all(26),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: Brand.neon.withValues(alpha: 0.1), border: Border.all(color: Brand.neon.withValues(alpha: 0.3))),
                child: Icon(widget.icon, color: Brand.neon, size: 22),
              ),
              const SizedBox(height: 20),
              Text(widget.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Brand.text)),
              const SizedBox(height: 8),
              Text(widget.body, style: const TextStyle(fontSize: 14.5, height: 1.55, color: Brand.text2)),
            ]),
          ),
        ),
      );
}

class _Stats extends StatelessWidget {
  const _Stats();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    // verified in the app: 41 gauge designs, 76 clocks (gallery count), 70 ambient sounds, EN + AR
    final items = [(41, s['st_1']), (76, s['st_2']), (70, s['st_3']), (2, s['st_4'])];
    final cols = w >= 800 ? 4 : 2;
    return LayoutBuilder(builder: (_, c) {
      final cw = c.maxWidth / cols;
      return Wrap(children: [
        for (final (v, label) in items)
          SizedBox(
            width: cw,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              child: Column(children: [
                _CountUp(value: v, style: TextStyle(fontSize: w < 640 ? 44 : 60, fontWeight: FontWeight.w800, letterSpacing: -2, color: Brand.text, fontFamily: 'Inter')),
                const SizedBox(height: 6),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: Brand.text2)),
              ]),
            ),
          ),
      ]);
    });
  }
}

class _CountUp extends StatelessWidget {
  final int value;
  final TextStyle style;
  const _CountUp({required this.value, required this.style});

  @override
  Widget build(BuildContext context) {
    final grad = ShaderMask(
      shaderCallback: (r) => const LinearGradient(colors: [Brand.text, Brand.neonSoft]).createShader(r),
      child: Text('$value', style: style, textDirection: TextDirection.ltr),
    );
    if (reduceMotion(context)) return grad;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 1600),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => ShaderMask(
        shaderCallback: (r) => const LinearGradient(colors: [Brand.text, Brand.neonSoft]).createShader(r),
        child: Semantics(label: '$value', child: ExcludeSemantics(child: Text('${v.round()}', style: style, textDirection: TextDirection.ltr))),
      ),
    );
  }
}
