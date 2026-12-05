// Hero: cinematic car interior (real AFREET DRIVE car-display photo), animated mark, headline, CTAs.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../analytics.dart';
import '../brand.dart';
import '../i18n.dart';
import '../nav.dart';
import '../widgets.dart';

const heroImage = 'assets/screenshots/dashboard-wide.jpeg';

class HeroSection extends StatefulWidget {
  const HeroSection({super.key});

  @override
  State<HeroSection> createState() => _HeroState();
}

class _HeroState extends State<HeroSection> with TickerProviderStateMixin {
  // intro: mark draws, text rises
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  // slow camera drift on the photo
  late final AnimationController _drift = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _intro.value = 1;
      _drift.stop();
    } else {
      if (_intro.value == 0) _intro.forward();
      if (!_drift.isAnimating) _drift.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _drift.dispose();
    super.dispose();
  }

  Animation<double> _step(double a, double b) => CurvedAnimation(parent: _intro, curve: Interval(a, b, curve: Curves.easeOutCubic));

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 1024;
    final phone = size.width < 640;
    final h = math.max(phone ? 0.0 : 680.0, size.height);

    Widget rise(Widget child, double a, double b) {
      final an = _step(a, b);
      return AnimatedBuilder(
        animation: an,
        builder: (_, c) => Opacity(opacity: an.value, child: Transform.translate(offset: Offset(0, 24 * (1 - an.value)), child: c)),
        child: child,
      );
    }

    final titleSize = phone ? 40.0 : (wide ? 60.0 : 56.0);
    final copy = Column(
      crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _intro,
          builder: (_, _) => LogoMark(size: phone ? 52 : 64, progress: _step(0, 0.45).value),
        ),
        const SizedBox(height: 26),
        rise(Pill(s['hero_eyebrow'], icon: Icons.directions_car_filled_rounded), 0.2, 0.55),
        const SizedBox(height: 22),
        rise(
          Semantics(
            header: true,
            child: Text(
              s['hero_title'],
              textAlign: wide ? TextAlign.start : TextAlign.center,
              style: TextStyle(fontSize: titleSize, height: 1.04, fontWeight: FontWeight.w800, letterSpacing: -2, color: Brand.text),
            ),
          ),
          0.3,
          0.7,
        ),
        const SizedBox(height: 22),
        rise(
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Text(s['hero_sub'], textAlign: wide ? TextAlign.start : TextAlign.center, style: TextStyle(fontSize: phone ? 16 : 18, height: 1.6, color: Brand.text2)),
          ),
          0.4,
          0.8,
        ),
        const SizedBox(height: 34),
        rise(
          Wrap(
            spacing: 14,
            runSpacing: 12,
            alignment: wide ? WrapAlignment.start : WrapAlignment.center,
            children: [
              PrimaryButton(key: const ValueKey('hero-get'), label: s['cta_get'], icon: Icons.arrow_forward_rounded, onTap: () => getApp(context, 'hero')),
              GhostButton(
                key: const ValueKey('hero-license'),
                label: s['hero_license'],
                icon: Icons.workspace_premium_rounded,
                onTap: () => unlockPremium(context, 'hero'),
              ),
            ],
          ),
          0.5,
          0.9,
        ),
        const SizedBox(height: 16),
        rise(
          TextButton.icon(
            key: const ValueKey('hero-explore'),
            onPressed: () {
              track('explore_features_click', {'location': 'hero'});
              SiteNav.goTo(context, 'features');
            },
            icon: const Icon(Icons.explore_rounded, size: 18, color: Brand.neon),
            label: Text(s['hero_explore'], style: const TextStyle(color: Brand.neon, fontWeight: FontWeight.w600, decoration: TextDecoration.underline, decorationColor: Brand.neon)),
          ),
          0.55,
          0.9,
        ),
        const SizedBox(height: 18),
        rise(
          Wrap(
            spacing: 18,
            runSpacing: 8,
            alignment: wide ? WrapAlignment.start : WrapAlignment.center,
            children: [
              for (final t in [s['hero_proof_1'], s['hero_proof_2'], s.f('hero_proof_3', {'price': Offer.money(Offer.lifetime, s.lang)})])
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.check_circle_rounded, size: 16, color: Brand.neon),
                  const SizedBox(width: 6),
                  Text(t, style: const TextStyle(fontSize: 14, color: Brand.text, fontWeight: FontWeight.w600)),
                ]),
            ],
          ),
          0.58,
          0.95,
        ),
        const SizedBox(height: 16),
        rise(Text(s['hero_note'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Brand.text3)), 0.6, 1),
      ],
    );

    final photo = AnimatedBuilder(
      animation: _drift,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_drift.value);
        return Transform.scale(scale: 1.04 + 0.06 * t, alignment: Alignment(0.2 - 0.3 * t, -0.1), child: child);
      },
      child: Semantics(
        image: true,
        label: s['hero_img'],
        child: Image.asset(heroImage, fit: BoxFit.cover, alignment: const Alignment(0.1, -0.2), cacheWidth: 1800, filterQuality: FilterQuality.medium),
      ),
    );

    final dir = Directionality.of(context);
    // fade the photo into black on the text side
    final fadeBegin = dir == TextDirection.ltr ? Alignment.centerLeft : Alignment.centerRight;
    final fadeEnd = dir == TextDirection.ltr ? Alignment.centerRight : Alignment.centerLeft;

    if (wide) {
      return SizedBox(
        height: h,
        child: Stack(fit: StackFit.expand, children: [
          PositionedDirectional(top: 0, bottom: 0, end: 0, width: size.width * 0.66, child: ClipRect(child: photo)),
          // cinematic grading
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: fadeBegin, end: fadeEnd, stops: const [0.40, 0.62, 0.80, 1], colors: [Brand.bg0, Brand.bg0.withValues(alpha: 0.72), Brand.bg0.withValues(alpha: 0.2), Brand.bg0.withValues(alpha: 0.1)]),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.2, 0.75, 1], colors: [Brand.bg0, Colors.transparent, Colors.transparent, Brand.bg0]),
            ),
          ),
          const PositionedDirectional(start: -160, top: 80, child: Glow(size: 640, opacity: 0.10)),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(48, 68, 48, 0),
                child: Align(alignment: AlignmentDirectional.centerStart, child: SizedBox(width: 700, child: copy)),
              ),
            ),
          ),
          const Positioned(left: 0, right: 0, bottom: 28, child: _ScrollCue()),
        ]),
      );
    }

    // phones / tablets: the car display on top, copy below
    final imgH = phone ? size.width * 0.86 : size.width * 0.62;
    return Column(children: [
      SizedBox(
        height: imgH + 68,
        child: Stack(fit: StackFit.expand, children: [
          Padding(padding: const EdgeInsets.only(top: 68), child: ClipRect(child: photo)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.22, 0.7, 1], colors: [Brand.bg0, Colors.transparent, Colors.transparent, Brand.bg0]),
            ),
          ),
        ]),
      ),
      Transform.translate(
        offset: const Offset(0, -40),
        child: Padding(padding: EdgeInsets.symmetric(horizontal: phone ? 20 : 48), child: copy),
      ),
    ]);
  }
}

class _ScrollCue extends StatefulWidget {
  const _ScrollCue();

  @override
  State<_ScrollCue> createState() => _ScrollCueState();
}

class _ScrollCueState extends State<_ScrollCue> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.stop();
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
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(S.of(context)['hero_scroll'].toUpperCase(), style: const TextStyle(fontSize: 10, letterSpacing: 3, color: Brand.text3)),
          const SizedBox(height: 10),
          Container(
            width: 1.5,
            height: 40,
            color: Brand.stroke,
            alignment: Alignment.topCenter,
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => Transform.translate(offset: Offset(0, 30 * _c.value), child: Container(width: 1.5, height: 10, color: Brand.neon.withValues(alpha: 1 - _c.value))),
            ),
          ),
        ]),
      );
}
