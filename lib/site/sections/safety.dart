// Safety & SOS: the real Car SOS flow, supporting safety features and an explicit disclaimer.
import 'package:flutter/material.dart';

import '../art.dart';
import '../brand.dart';
import '../i18n.dart';
import '../widgets.dart';

class SafetySection extends StatelessWidget {
  const SafetySection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 1024;
    const steps = [
      (Icons.sensors_rounded, 'sf_1', Brand.neon),
      (Icons.crisis_alert_rounded, 'sf_2', Brand.amber),
      (Icons.timer_rounded, 'sf_3', Brand.amber),
      (Icons.sms_rounded, 'sf_4', Brand.red),
    ];
    const more = [
      (Icons.enhanced_encryption_rounded, 'sf_more_1'),
      (Icons.science_rounded, 'sf_more_2'),
      (Icons.lock_rounded, 'sf_more_3'),
      (Icons.notifications_active_rounded, 'sf_more_4'),
    ];

    final timeline = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, (icon, k, color)) in steps.indexed)
        Reveal(
          delay: Duration(milliseconds: 100 * i),
          child: _Step(icon: icon, color: color, index: i + 1, title: s['${k}_t'], body: s['${k}_d'], last: i == steps.length - 1),
        ),
    ]);

    final phone = Stack(alignment: Alignment.center, children: [
      const Glow(size: 460, color: Brand.amber, opacity: 0.08),
      PhoneFrame(asset: 'assets/screenshots/3.jpeg', width: wide ? 280 : 230, label: s['f_sos_n']),
      PositionedDirectional(
        end: wide ? 0 : 10,
        bottom: 30,
        child: Glass(
          blur: true,
          radius: 22,
          padding: const EdgeInsets.all(10),
          child: SizedBox(width: 110, height: 110, child: ArtView(Art.countdown, icon: Icons.sos_rounded)),
        ),
      ),
    ]);

    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['sf_kicker'], title: s['sf_title'], sub: s['sf_sub'])),
        const SizedBox(height: 56),
        wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(flex: 6, child: timeline),
                const SizedBox(width: 56),
                Expanded(flex: 5, child: Reveal(child: phone)),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Reveal(child: phone), const SizedBox(height: 40), timeline]),
        const SizedBox(height: 48),
        LayoutBuilder(builder: (_, c) {
          final cols = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 560 ? 2 : 1);
          const gap = 14.0;
          final cw = (c.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final (i, (icon, k)) in more.indexed)
              SizedBox(
                width: cw,
                child: Reveal(
                  delay: Duration(milliseconds: 80 * i),
                  child: Glass(
                    padding: const EdgeInsets.all(20),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(icon, color: Brand.neon, size: 22),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s['${k}_t'], style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Brand.text)),
                          const SizedBox(height: 4),
                          Text(s['${k}_d'], style: const TextStyle(fontSize: 13.5, height: 1.5, color: Brand.text2)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
          ]);
        }),
        const SizedBox(height: 24),
        Reveal(
          child: Container(
            key: const ValueKey('sos-disclaimer'),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Brand.amber.withValues(alpha: 0.06),
              border: Border.all(color: Brand.amber.withValues(alpha: 0.3)),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_rounded, color: Brand.amber, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(s['sf_disclaimer'], style: const TextStyle(fontSize: 14, height: 1.55, color: Brand.text))),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int index;
  final String title, body;
  final bool last;
  const _Step({required this.icon, required this.color, required this.index, required this.title, required this.body, required this.last});

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Column(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.12), border: Border.all(color: color.withValues(alpha: 0.55))),
              child: Icon(icon, color: color, size: 21),
            ),
            if (!last) Expanded(child: Container(width: 1.5, margin: const EdgeInsets.symmetric(vertical: 6), color: Brand.stroke)),
          ]),
          const SizedBox(width: 18),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 8, bottom: last ? 0 : 28),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('0$index  ·  $title', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Brand.text)),
                const SizedBox(height: 6),
                Text(body, style: const TextStyle(fontSize: 15, height: 1.55, color: Brand.text2)),
              ]),
            ),
          ),
        ]),
      );
}

