// Real proof: AFREET DRIVE on real car displays (photos) + a tour of real phone captures.
// Each shot carries a short benefit caption (g_<id>_t title, g_<id>_d line) in EN + AR.
import 'package:flutter/material.dart';

import '../analytics.dart';
import '../brand.dart';
import '../i18n.dart';
import '../nav.dart';
import '../widgets.dart';

/// Car-display photos: (asset, caption id, width / height).
const carShots = [
  ('assets/screenshots/dashboard-wide.jpeg', 'dash', 1448 / 1086),
  ('assets/screenshots/home-tall.jpeg', 'tall', 1086 / 1448),
  ('assets/screenshots/clock-flip.jpeg', 'flip', 1448 / 1086),
  ('assets/screenshots/clock-energy-ring.jpeg', 'ring', 1086 / 1448),
  ('assets/screenshots/clock-hour-scale.jpeg', 'scale', 1448 / 1086),
  ('assets/screenshots/clock-analog.jpeg', 'analog', 1086 / 1448),
];

/// Phone captures (1080x2340): (asset, caption id).
const phoneShots = [
  ('assets/screenshots/8.jpeg', 'p_all'),
  ('assets/screenshots/2.jpeg', 'p_gauges'),
  ('assets/screenshots/phone-layouts.jpeg', 'p_layouts'),
  ('assets/screenshots/9.jpeg', 'p_voice'),
  ('assets/screenshots/3.jpeg', 'p_sos'),
  ('assets/screenshots/phone-parking.jpeg', 'p_parking'),
  ('assets/screenshots/phone-podcasts.jpeg', 'p_podcasts'),
  ('assets/screenshots/phone-ambient.jpeg', 'p_ambient'),
  ('assets/screenshots/4.jpeg', 'p_clocks'),
];

// ============================================================================ real cars

class RealCarsSection extends StatelessWidget {
  const RealCarsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final h = w < 640 ? 300.0 : (w < 1024 ? 380.0 : 460.0);
    return Section(
      top: 110,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['gc_kicker'], title: s['gc_title'], sub: s['gc_sub'], center: true)),
        const SizedBox(height: 44),
        Reveal(
          child: _Rail(
            height: h,
            itemCount: carShots.length,
            itemBuilder: (i) {
              final (asset, id, aspect) = carShots[i];
              return _CarCard(
                key: ValueKey('car-$id'),
                asset: asset,
                width: h * aspect,
                height: h,
                title: s['g_${id}_t'],
                line: s['g_${id}_d'],
                onTap: () => _openViewer(context, i),
              );
            },
          ),
        ),
        const SizedBox(height: 34),
        const Reveal(child: _CtaRow(from: 'real_cars')),
      ]),
    );
  }

  static void _openViewer(BuildContext context, int start) {
    track('gallery_open', {'shot': carShots[start].$2});
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (_) => _Viewer(start: start),
    );
  }
}

class _CarCard extends StatefulWidget {
  final String asset, title, line;
  final double width, height;
  final VoidCallback onTap;
  const _CarCard({super.key, required this.asset, required this.width, required this.height, required this.title, required this.line, required this.onTap});

  @override
  State<_CarCard> createState() => _CarCardState();
}

class _CarCardState extends State<_CarCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Semantics(
            button: true,
            image: true,
            label: widget.title,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              width: widget.width,
              height: widget.height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: _hover ? Brand.neon.withValues(alpha: 0.5) : Brand.strokeHi),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 30, offset: const Offset(0, 16))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(21),
                child: Stack(fit: StackFit.expand, children: [
                  AnimatedScale(
                    scale: _hover ? 1.04 : 1,
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    child: Image.asset(widget.asset, fit: BoxFit.cover, cacheWidth: 1000, filterQuality: FilterQuality.medium),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.5, 1],
                        colors: [Colors.transparent, Colors.black.withValues(alpha: 0.85)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 18,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(widget.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Brand.text, height: 1.25)),
                      const SizedBox(height: 4),
                      Text(widget.line, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, color: Brand.text2, height: 1.45)),
                    ]),
                  ),
                  PositionedDirectional(
                    top: 14,
                    end: 14,
                    child: AnimatedOpacity(
                      opacity: _hover ? 1 : 0.7,
                      duration: const Duration(milliseconds: 200),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), shape: BoxShape.circle, border: Border.all(color: Brand.strokeHi)),
                        child: const Icon(Icons.zoom_out_map_rounded, size: 16, color: Brand.text),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// Full-screen photo viewer with previous / next.
class _Viewer extends StatefulWidget {
  final int start;
  const _Viewer({required this.start});

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late int _i = widget.start;

  void _step(int d) => setState(() => _i = (_i + d) % carShots.length);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final (asset, id, _) = carShots[_i];
    final size = MediaQuery.sizeOf(context);
    Widget arrow(IconData icon, int d, String key) => IconButton(
          key: ValueKey(key),
          onPressed: () => _step(d),
          iconSize: 30,
          style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.08)),
          icon: Icon(icon, color: Brand.text),
        );
    return Dialog.fullscreen(
      backgroundColor: Colors.transparent,
      child: SafeArea(
        child: Column(children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: IconButton(
              key: const ValueKey('viewer-close'),
              tooltip: s['close'],
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded, color: Brand.text, size: 28),
            ),
          ),
          Expanded(
            child: Row(children: [
              if (size.width >= 640) arrow(Icons.chevron_left_rounded, Directionality.of(context) == TextDirection.ltr ? -1 : 1, 'viewer-left'),
              Expanded(
                child: GestureDetector(
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v.abs() > 100) _step(v < 0 ? 1 : -1);
                  },
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: InteractiveViewer(
                      key: ValueKey(asset),
                      maxScale: 3,
                      child: Center(child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset(asset, fit: BoxFit.contain))),
                    ),
                  ),
                ),
              ),
              if (size.width >= 640) arrow(Icons.chevron_right_rounded, Directionality.of(context) == TextDirection.ltr ? 1 : -1, 'viewer-right'),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(children: [
              Text(s['g_${id}_t'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.text)),
              const SizedBox(height: 6),
              Text(s['g_${id}_d'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Brand.text2, height: 1.5)),
              const SizedBox(height: 10),
              Text('${_i + 1} / ${carShots.length}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12, color: Brand.text3)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ============================================================================ phone tour

class PhoneTourSection extends StatelessWidget {
  const PhoneTourSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final pw = w < 640 ? 200.0 : 236.0;
    return Section(
      top: 130,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['gp_kicker'], title: s['gp_title'], sub: s['gp_sub'], center: true)),
        const SizedBox(height: 44),
        Reveal(
          child: _Rail(
            height: pw * 2340 / 1080 + pw * 0.06 + 96,
            itemCount: phoneShots.length,
            itemBuilder: (i) {
              final (asset, id) = phoneShots[i];
              return SizedBox(
                key: ValueKey('phone-$id'),
                width: pw,
                child: Column(children: [
                  PhoneFrame(asset: asset, width: pw, label: s['g_${id}_t']),
                  const SizedBox(height: 16),
                  Text(s['g_${id}_t'], textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Brand.text)),
                  const SizedBox(height: 4),
                  Text(s['g_${id}_d'], textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Brand.text2, height: 1.4)),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

// ============================================================================ shared

/// Horizontal rail that bleeds to the screen edge, with arrow buttons on wide screens.
class _Rail extends StatefulWidget {
  final double height;
  final int itemCount;
  final Widget Function(int) itemBuilder;
  const _Rail({required this.height, required this.itemCount, required this.itemBuilder});

  @override
  State<_Rail> createState() => _RailState();
}

class _RailState extends State<_Rail> {
  final _c = ScrollController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _by(double dx) {
    if (!_c.hasClients) return;
    final to = (_c.offset + dx).clamp(0.0, _c.position.maxScrollExtent);
    _c.animateTo(to, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    final rail = SizedBox(
      height: widget.height,
      child: ListView.separated(
        controller: _c,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: widget.itemCount,
        separatorBuilder: (_, _) => const SizedBox(width: 18),
        itemBuilder: (_, i) => Center(child: widget.itemBuilder(i)),
      ),
    );
    if (!wide) return rail;
    // arrows scroll "forward" in reading order (ListView already flips in RTL)
    return Column(children: [
      rail,
      const SizedBox(height: 18),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _ArrowBtn(icon: Icons.arrow_back_rounded, onTap: () => _by(-520)),
        const SizedBox(width: 12),
        _ArrowBtn(icon: Icons.arrow_forward_rounded, onTap: () => _by(520)),
      ]),
    ]);
  }
}

class _ArrowBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _ArrowBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onTap,
        style: IconButton.styleFrom(backgroundColor: Brand.surfaceHi, side: const BorderSide(color: Brand.stroke)),
        icon: Icon(icon, color: Brand.text, size: 20),
      );
}

/// Try free + buy on WhatsApp.
class _CtaRow extends StatelessWidget {
  final String from;
  const _CtaRow({required this.from});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 12, children: [
      PrimaryButton(label: s['cta_get'], icon: Icons.arrow_forward_rounded, onTap: () => getApp(context, from)),
      GhostButton(label: s['cta_buy_wa'], icon: Icons.chat_rounded, onTap: () => openWhatsApp(context, from)),
    ]);
  }
}
