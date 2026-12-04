// YouTube on the car screen: the headline reason to get AFREET DRIVE. Real car photo + what YouTube does in the app.
// Copy rule: never claims video plays while driving, never says it is blocked (see i18n yt_* keys).
import 'package:flutter/material.dart';

import '../brand.dart';
import '../i18n.dart';
import '../nav.dart';
import '../widgets.dart';

class YouTubeSection extends StatelessWidget {
  const YouTubeSection({super.key});

  static const shot = 'assets/screenshots/dashboard-wide.jpeg';

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 1024;
    const points = [
      (Icons.keyboard_voice_rounded, 'yt_1'),
      (Icons.history_rounded, 'yt_2'),
      (Icons.music_note_rounded, 'yt_3'),
      (Icons.child_care_rounded, 'yt_4'),
      (Icons.cast_rounded, 'yt_5'),
      (Icons.favorite_rounded, 'yt_6'),
    ];

    final visual = Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
      const Positioned.fill(child: IgnorePointer(child: Center(child: Glow(size: 640, opacity: 0.16, color: _ytRed)))),
      Reveal(child: DisplayShot(key: const ValueKey('yt-shot'), asset: shot, aspect: 1448 / 1086, label: s['yt_img'])),
      PositionedDirectional(
        top: -14,
        start: 18,
        child: Reveal(
          delay: const Duration(milliseconds: 200),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: _ytRed,
              borderRadius: BorderRadius.circular(99),
              boxShadow: [BoxShadow(color: _ytRed.withValues(alpha: 0.45), blurRadius: 24, offset: const Offset(0, 8))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 6),
              Text(s['yt_badge'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
            ]),
          ),
        ),
      ),
    ]);

    final cards = LayoutBuilder(builder: (_, c) {
      const gap = 12.0;
      final cols = c.maxWidth >= 520 ? 2 : 1;
      final cw = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final (i, (icon, k)) in points.indexed)
          SizedBox(
            width: cw,
            child: Reveal(
              delay: Duration(milliseconds: 70 * i),
              child: Glass(
                key: ValueKey('yt-point-$k'),
                padding: const EdgeInsets.all(18),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: _ytRed.withValues(alpha: 0.14), border: Border.all(color: _ytRed.withValues(alpha: 0.45))),
                    child: Icon(icon, color: const Color(0xFFFF6B6B), size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s['${k}_t'], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Brand.text)),
                      const SizedBox(height: 5),
                      Text(s['${k}_d'], style: const TextStyle(fontSize: 14, height: 1.5, color: Brand.text2)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
      ]);
    });

    final cta = Wrap(spacing: 14, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, alignment: wide ? WrapAlignment.start : WrapAlignment.center, children: [
      PrimaryButton(key: const ValueKey('yt-cta'), label: s['yt_cta'], icon: Icons.play_arrow_rounded, onTap: () => getApp(context, 'youtube')),
      Text(s['yt_note'], style: const TextStyle(fontSize: 13.5, color: Brand.text3)),
    ]);

    return Section(
      top: 120,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['yt_kicker'], title: s['yt_title'], sub: s['yt_sub'], center: true)),
        const SizedBox(height: 56),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(flex: 11, child: visual),
            const SizedBox(width: 48),
            Expanded(flex: 10, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [cards, const SizedBox(height: 28), cta])),
          ])
        else ...[
          visual,
          const SizedBox(height: 36),
          cards,
          const SizedBox(height: 28),
          Center(child: cta),
        ],
      ]),
    );
  }
}

const _ytRed = Color(0xFFE62117);
