// Reusable AFREET DRIVE design-system widgets.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'brand.dart';

// ============================================================================ layout

/// Centered, width-limited section with responsive horizontal padding.
class Section extends StatelessWidget {
  final Widget child;
  final double top, bottom, maxWidth;
  const Section({super.key, required this.child, this.top = 120, this.bottom = 0, this.maxWidth = 1200});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final pad = w < 640 ? 20.0 : (w < 1024 ? 36.0 : 48.0);
    final scale = w < 640 ? 0.6 : 1.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, top * scale, pad, bottom * scale),
      child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: SizedBox(width: double.infinity, child: child))),
    );
  }
}

class Kicker extends StatelessWidget {
  final String text;
  final Color color;
  const Kicker(this.text, {super.key, this.color = Brand.neon});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 18, height: 1.5, color: color),
        const SizedBox(width: 10),
        Flexible(child: Text(text, style: TextStyle(fontSize: 12, letterSpacing: 2.4, fontWeight: FontWeight.w600, color: color))),
      ]);
}

/// Section heading: kicker, title, optional subtitle.
class Heading extends StatelessWidget {
  final String kicker, title;
  final String? sub;
  final bool center;
  const Heading({super.key, required this.kicker, required this.title, this.sub, this.center = false});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final size = w < 640 ? 32.0 : (w < 1024 ? 42.0 : 52.0);
    final align = center ? TextAlign.center : TextAlign.start;
    return Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
      Kicker(kicker),
      const SizedBox(height: 18),
      Semantics(
        header: true,
        child: Text(title, textAlign: align, style: TextStyle(fontSize: size, height: 1.12, fontWeight: FontWeight.w800, letterSpacing: -1.2, color: Brand.text)),
      ),
      if (sub != null) ...[
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Text(sub!, textAlign: align, style: TextStyle(fontSize: w < 640 ? 16 : 18, height: 1.6, color: Brand.text2)),
        ),
      ],
    ]);
  }
}

// ============================================================================ surfaces

/// Subtle glass panel.
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? glow;
  final bool blur;
  final Color? border;
  const Glass({super.key, required this.child, this.padding = const EdgeInsets.all(24), this.radius = 24, this.glow, this.blur = false, this.border});

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: 0.06), Colors.white.withValues(alpha: 0.02)],
        ),
        border: Border.all(color: border ?? Brand.stroke),
        boxShadow: [if (glow != null) BoxShadow(color: glow!.withValues(alpha: 0.14), blurRadius: 60, spreadRadius: -10)],
      ),
      child: child,
    );
    if (!blur) return box;
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: box));
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, {super.key, this.color = Brand.neon, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 6)],
          Flexible(child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color, height: 1.2))),
        ]),
      );
}

// ============================================================================ motion

/// Fades + slides its child in the first time it scrolls into view. Static with reduced motion.
class Reveal extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final double dy;
  const Reveal({super.key, required this.child, this.delay = Duration.zero, this.dy = 28});

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  ScrollPosition? _pos;
  bool _shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.value = 1;
      _shown = true;
      return;
    }
    final p = Scrollable.maybeOf(context)?.position;
    if (p != _pos) {
      _pos?.removeListener(_onScroll);
      _pos = p?..addListener(_onScroll);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  bool _scheduled = false;
  Timer? _timer;

  // positions are only valid after layout, so measure after the frame
  void _onScroll() {
    if (_scheduled || _shown) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      _check();
    });
  }

  void _check() {
    if (_shown || !mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final h = MediaQuery.sizeOf(context).height;
    if (top < h * 0.92 && top + box.size.height > 0) {
      _shown = true;
      _pos?.removeListener(_onScroll);
      if (widget.delay == Duration.zero) {
        _c.forward();
      } else {
        _timer = Timer(widget.delay, () {
          if (mounted) _c.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _pos?.removeListener(_onScroll);
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: a,
      // morph in: rises, swings up from a slight 3D tilt (top edge away from the viewer) and scales to size
      builder: (_, child) {
        final t = 1 - a.value;
        if (t == 0) return child!;
        return Opacity(
          opacity: a.value,
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0011)
              ..translateByDouble(0, widget.dy * t, 0, 1)
              ..rotateX(-0.32 * t)
              ..scaleByDouble(1 - 0.04 * t, 1 - 0.04 * t, 1, 1),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// 3D tilt toward the pointer, with a soft moving glare: for real screenshots and photos.
/// [maxTilt] in radians. Flat with reduced motion and on touch screens (no hover).
class Tilt3D extends StatefulWidget {
  final Widget child;
  final double maxTilt;
  final BorderRadius radius;
  const Tilt3D({super.key, required this.child, this.maxTilt = 0.12, this.radius = const BorderRadius.all(Radius.circular(22))});

  @override
  State<Tilt3D> createState() => _Tilt3DState();
}

class _Tilt3DState extends State<Tilt3D> {
  Offset _p = Offset.zero; // -1..1 in both axes, 0 = centre

  void _move(PointerEvent e) {
    final size = context.size;
    if (size == null || size.isEmpty) return;
    final x = ((e.localPosition.dx / size.width) * 2 - 1).clamp(-1.0, 1.0);
    final y = ((e.localPosition.dy / size.height) * 2 - 1).clamp(-1.0, 1.0);
    setState(() => _p = Offset(x, y));
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    return MouseRegion(
        onHover: _move,
        onExit: (_) => setState(() => _p = Offset.zero),
        child: TweenAnimationBuilder<Offset>(
          tween: Tween(end: _p),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          builder: (_, p, child) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateX(-p.dy * widget.maxTilt)
              ..rotateY(p.dx * widget.maxTilt),
            child: Stack(fit: StackFit.passthrough, children: [
              child!,
              if (p != Offset.zero)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: widget.radius,
                        gradient: RadialGradient(
                          center: Alignment(p.dx, p.dy),
                          radius: 0.9,
                          colors: [Colors.white.withValues(alpha: 0.14 * p.distance.clamp(0, 1)), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          child: widget.child,
        ),
      );
  }
}

/// Scroll-driven 3D: the child starts tilted back like a car display seen from the driver's seat
/// and flattens as it reaches the middle of the screen. Static with reduced motion.
class ScrollTilt3D extends StatefulWidget {
  final Widget child;
  final double maxTilt;
  const ScrollTilt3D({super.key, required this.child, this.maxTilt = 0.5});

  @override
  State<ScrollTilt3D> createState() => _ScrollTilt3DState();
}

class _ScrollTilt3DState extends State<ScrollTilt3D> {
  ScrollPosition? _pos;
  double _t = 1; // 1 = fully tilted, 0 = flat

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = Scrollable.maybeOf(context)?.position;
    if (p != _pos) {
      _pos?.removeListener(_update);
      _pos = p?..addListener(_update);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  void _update() {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return;
    final h = MediaQuery.sizeOf(context).height;
    final centre = box.localToGlobal(Offset.zero).dy + box.size.height / 2;
    // fully tilted when entering at the bottom, flat once the centre passes 55% of the screen
    final t = ((centre - h * 0.55) / (h * 0.5)).clamp(0.0, 1.0);
    if ((t - _t).abs() > 0.002) setState(() => _t = t);
  }

  @override
  void dispose() {
    _pos?.removeListener(_update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    final t = Curves.easeOut.transform(_t);
    return Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0009)
        ..rotateX(-widget.maxTilt * t)
        ..scaleByDouble(1 - 0.08 * t, 1 - 0.08 * t, 1, 1),
      child: widget.child,
    );
  }
}

// ============================================================================ buttons

class PrimaryButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool expand;
  final bool compact;
  const PrimaryButton({super.key, required this.label, required this.onTap, this.icon, this.expand = false, this.compact = false});

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _hover = false, _down = false;

  @override
  Widget build(BuildContext context) {
    final pad = widget.compact ? const EdgeInsets.symmetric(horizontal: 18, vertical: 11) : const EdgeInsets.symmetric(horizontal: 26, vertical: 17);
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.onTap,
          child: FocusableActionDetector(
            actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap())},
            child: AnimatedScale(
              scale: _down ? 0.97 : 1,
              duration: const Duration(milliseconds: 120),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: pad,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  gradient: Brand.goldGradient,
                  boxShadow: [BoxShadow(color: Brand.gold.withValues(alpha: _hover ? 0.42 : 0.18), blurRadius: _hover ? 34 : 22, spreadRadius: -4)],
                ),
                child: Row(mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(
                    child: Text(widget.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Brand.onGold, fontWeight: FontWeight.w700, fontSize: widget.compact ? 14 : 16, height: 1.2)),
                  ),
                  if (widget.icon != null) ...[
                    const SizedBox(width: 10),
                    AnimatedSlide(
                      offset: Offset(_hover ? 0.15 : 0, 0),
                      duration: const Duration(milliseconds: 200),
                      child: Icon(widget.icon, size: widget.compact ? 16 : 19, color: Brand.onGold),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GhostButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool expand;
  final bool compact;
  const GhostButton({super.key, required this.label, required this.onTap, this.icon, this.expand = false, this.compact = false});

  @override
  State<GhostButton> createState() => _GhostButtonState();
}

class _GhostButtonState extends State<GhostButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final pad = widget.compact ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10) : const EdgeInsets.symmetric(horizontal: 24, vertical: 16);
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: FocusableActionDetector(
            actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap())},
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: pad,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(99),
                color: Colors.white.withValues(alpha: _hover ? 0.09 : 0.04),
                border: Border.all(color: _hover ? Brand.neon.withValues(alpha: 0.6) : Brand.strokeHi),
              ),
              child: Row(mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (widget.icon != null) ...[Icon(widget.icon, size: widget.compact ? 16 : 18, color: _hover ? Brand.neon : Brand.text), const SizedBox(width: 9)],
                Flexible(
                  child: Text(widget.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Brand.text, fontWeight: FontWeight.w600, fontSize: widget.compact ? 14 : 16, height: 1.2)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================ brand mark

/// AFREET DRIVE mark: an "A" formed by two road lines meeting at a speed arc. [progress] 0..1 draws it.
class LogoMark extends StatelessWidget {
  final double size;
  final double progress;
  const LogoMark({super.key, this.size = 34, this.progress = 1});

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _MarkPainter(progress)));
}

class _MarkPainter extends CustomPainter {
  final double t;
  _MarkPainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final stroke = w * 0.085;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = Brand.neonGradient.createShader(Offset.zero & s);

    // outer arc (the gauge)
    final arcT = (t / 0.55).clamp(0.0, 1.0);
    final rect = Rect.fromCircle(center: Offset(w / 2, w * 0.56), radius: w * 0.42);
    canvas.drawArc(rect, math.pi * 0.86, math.pi * 1.28 * arcT, false, p);

    // the "A": two converging road lines
    final lineT = ((t - 0.35) / 0.5).clamp(0.0, 1.0);
    if (lineT > 0) {
      final apex = Offset(w / 2, w * 0.24);
      final l = Offset(w * 0.27, w * 0.86);
      final r = Offset(w * 0.73, w * 0.86);
      canvas.drawLine(l, Offset.lerp(l, apex, lineT)!, p);
      canvas.drawLine(r, Offset.lerp(r, apex, lineT)!, p);
    }
    // the crossbar: a needle
    final barT = ((t - 0.75) / 0.25).clamp(0.0, 1.0);
    if (barT > 0) {
      final a = Offset(w * 0.38, w * 0.64);
      final b = Offset(w * 0.62, w * 0.64);
      canvas.drawLine(a, Offset.lerp(a, b, barT)!, p..strokeWidth = stroke * 0.8);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter o) => o.t != t;
}

/// Mark + wordmark.
class Wordmark extends StatelessWidget {
  final double size;
  const Wordmark({super.key, this.size = 30});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        LogoMark(size: size),
        const SizedBox(width: 10),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'AFREET', style: TextStyle(fontWeight: FontWeight.w800, color: Brand.text, fontSize: size * 0.56, letterSpacing: 2.2, fontFamily: 'Inter')),
            TextSpan(text: ' DRIVE', style: TextStyle(fontWeight: FontWeight.w400, color: Brand.neon, fontSize: size * 0.56, letterSpacing: 2.2, fontFamily: 'Inter')),
          ]),
          textDirection: TextDirection.ltr,
        ),
      ]);
}

// ============================================================================ device frames

/// A phone frame around a real 1080x2340 screenshot.
class PhoneFrame extends StatelessWidget {
  final String asset;
  final double width;
  final String? label;
  const PhoneFrame({super.key, required this.asset, this.width = 260, this.label});

  @override
  Widget build(BuildContext context) {
    final r = width * 0.13;
    return Semantics(
      image: true,
      label: label,
      child: Container(
        width: width,
        padding: EdgeInsets.all(width * 0.03),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(r),
          color: const Color(0xFF111614),
          border: Border.all(color: Brand.strokeHi),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 40, offset: const Offset(0, 24)),
            BoxShadow(color: Brand.neon.withValues(alpha: 0.10), blurRadius: 60, spreadRadius: -12),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(r * 0.82),
          child: AspectRatio(
            aspectRatio: 1080 / 2340,
            child: Image.asset(asset, fit: BoxFit.cover, cacheWidth: (width * 2).round(), filterQuality: FilterQuality.medium),
          ),
        ),
      ),
    );
  }
}

/// A rounded car-display card around a real car screenshot (photo of a car display).
class DisplayShot extends StatelessWidget {
  final String asset;
  final double aspect;
  final String? label;
  const DisplayShot({super.key, required this.asset, required this.aspect, this.label});

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: label,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Brand.strokeHi),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.55), blurRadius: 40, offset: const Offset(0, 22))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AspectRatio(aspectRatio: aspect, child: Image.asset(asset, fit: BoxFit.cover, cacheWidth: 1400, filterQuality: FilterQuality.medium)),
          ),
        ),
      );
}

/// Soft radial light used behind visuals.
class Glow extends StatelessWidget {
  final double size;
  final Color color;
  final double opacity;
  const Glow({super.key, this.size = 420, this.color = Brand.neon, this.opacity = 0.16});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color.withValues(alpha: opacity), color.withValues(alpha: 0)]),
          ),
        ),
      );
}
