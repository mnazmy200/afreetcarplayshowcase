// Screenshot gallery: real photos of car displays running AFREET DRIVE and real phone-app captures,
// filterable by category, with a full-screen viewer (arrows, swipe, pinch-zoom, captions).
// Each shot carries a short benefit caption (g_<id>_t title, g_<id>_d line) in EN + AR.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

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

/// One gallery image. [cat] is 'car', 'clocks' or 'phone'.
class Shot {
  final String asset, id, cat;
  final double aspect;
  final bool phone;
  const Shot(this.asset, this.id, this.cat, this.aspect, {this.phone = false});

  /// Widget key on the gallery card ('car-dash', 'phone-p_sos', ...).
  String get key => phone ? 'phone-$id' : 'car-$id';
}

/// Every shot in gallery order: car displays first, then the phone app.
final List<Shot> allShots = [
  for (final (a, id, r) in carShots) Shot(a, id, id == 'dash' || id == 'tall' ? 'car' : 'clocks', r),
  for (final (a, id) in phoneShots) Shot(a, id, 'phone', 1080 / 2340, phone: true),
];

const galleryCats = ['all', 'car', 'clocks', 'phone'];

class GallerySection extends StatefulWidget {
  const GallerySection({super.key});

  @override
  State<GallerySection> createState() => _GallerySectionState();
}

class _GallerySectionState extends State<GallerySection> {
  String _cat = 'all';

  List<Shot> get _shots => [
    for (final s in allShots)
      if (_cat == 'all' || s.cat == _cat) s,
  ];

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final h = w < 640 ? 320.0 : (w < 1024 ? 400.0 : 480.0);
    final shots = _shots;
    return Section(
      top: 110,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Reveal(
            child: Heading(kicker: s['gl_kicker'], title: s['gl_title'], sub: s['gl_sub'], center: true),
          ),
          const SizedBox(height: 32),
          Reveal(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in galleryCats)
                  _Chip(
                    key: ValueKey('gal-cat-$c'),
                    label: s['gl_$c'],
                    selected: c == _cat,
                    onTap: () {
                      track('gallery_filter', {'cat': c});
                      setState(() => _cat = c);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          Reveal(
            // filter change: the old rail morphs out (shrinks, tilts away) while the new one morphs in
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: reduceMotion(context) ? 0 : 520),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: AnimatedBuilder(
                  animation: a,
                  builder: (_, c) => Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.001)
                      ..rotateY(0.35 * (1 - a.value))
                      ..scaleByDouble(0.92 + 0.08 * a.value, 0.92 + 0.08 * a.value, 1, 1),
                    child: c,
                  ),
                  child: child,
                ),
              ),
              child: _Rail(
                key: ValueKey('rail-$_cat'),
                height: h,
                itemCount: shots.length,
                itemBuilder: (i) {
                  final shot = shots[i];
                  return _ShotCard(
                    key: ValueKey(shot.key),
                    shot: shot,
                    width: h * shot.aspect,
                    height: h,
                    title: s['g_${shot.id}_t'],
                    line: s['g_${shot.id}_d'],
                    onTap: () => openGalleryViewer(context, shots, i, heroTag: 'gal-${shot.key}'),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 34),
          const Reveal(child: _CtaRow(from: 'gallery')),
        ],
      ),
    );
  }
}

/// Opens the full-screen viewer on [shots] at [start]. The tapped image morphs from its card
/// ([heroTag]) into the viewer and back.
void openGalleryViewer(BuildContext context, List<Shot> shots, int start, {String? heroTag}) {
  track('gallery_open', {'shot': shots[start].id});
  final still = reduceMotion(context);
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.94),
      barrierLabel: S.of(context)['close'],
      transitionDuration: Duration(milliseconds: still ? 0 : 520),
      reverseTransitionDuration: Duration(milliseconds: still ? 0 : 420),
      pageBuilder: (_, _, _) => _Viewer(shots: shots, start: start, heroTag: heroTag),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: child,
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          color: selected ? Brand.neon.withValues(alpha: 0.18) : Brand.surface,
          border: Border.all(color: selected ? Brand.neon : Brand.stroke),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: selected ? Brand.text : Brand.text2),
        ),
      ),
    ),
  );
}

class _ShotCard extends StatefulWidget {
  final Shot shot;
  final String title, line;
  final double width, height;
  final VoidCallback onTap;
  const _ShotCard({super.key, required this.shot, required this.width, required this.height, required this.title, required this.line, required this.onTap});

  @override
  State<_ShotCard> createState() => _ShotCardState();
}

class _ShotCardState extends State<_ShotCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final phone = widget.shot.phone;
    return Tilt3D(
      radius: BorderRadius.circular(phone ? 28 : 22),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Semantics(
            button: true,
            image: true,
            label: '${widget.title}. ${phone ? s['gl_capture'] : s['gl_photo']}',
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              width: widget.width,
              height: widget.height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(phone ? 28 : 22),
                border: Border.all(color: _hover ? Brand.gold.withValues(alpha: 0.6) : Brand.strokeHi, width: phone ? 3 : 1),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 30, offset: const Offset(0, 16))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(phone ? 25 : 21),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: _hover ? 1.04 : 1,
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeOutCubic,
                      child: Hero(
                        tag: 'gal-${widget.shot.key}',
                        child: Image.asset(widget.shot.asset, fit: BoxFit.cover, cacheWidth: phone ? 560 : 1000, filterQuality: FilterQuality.medium),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.55, 1],
                          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.88)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: phone ? 15 : 19, fontWeight: FontWeight.w800, color: Brand.text, height: 1.25),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.line,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: phone ? 12 : 13.5, color: Brand.text2, height: 1.45),
                          ),
                        ],
                      ),
                    ),
                    PositionedDirectional(
                      top: 12,
                      end: 12,
                      child: AnimatedOpacity(
                        opacity: _hover ? 1 : 0.7,
                        duration: const Duration(milliseconds: 200),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                            border: Border.all(color: Brand.strokeHi),
                          ),
                          child: const Icon(Icons.zoom_out_map_rounded, size: 16, color: Brand.text),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen viewer with previous / next, swipe, keyboard arrows and pinch-zoom.
class _Viewer extends StatefulWidget {
  final List<Shot> shots;
  final int start;
  final String? heroTag;
  const _Viewer({required this.shots, required this.start, this.heroTag});

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late int _i = widget.start;

  void _step(int d) => setState(() => _i = (_i + d) % widget.shots.length);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final shot = widget.shots[_i];
    final size = MediaQuery.sizeOf(context);
    final ltr = Directionality.of(context) == TextDirection.ltr;
    Widget arrow(IconData icon, int d, String key) => IconButton(
      key: ValueKey(key),
      onPressed: () => _step(d),
      iconSize: 30,
      style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.08)),
      icon: Icon(icon, color: Brand.text),
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _step(ltr ? -1 : 1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _step(ltr ? 1 : -1),
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop(),
      },
      child: Focus(
        autofocus: true,
        child: Dialog.fullscreen(
          backgroundColor: Colors.transparent,
          child: SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    const SizedBox(width: 16),
                    Pill(shot.phone ? s['gl_capture'] : s['gl_photo'], icon: shot.phone ? Icons.smartphone_rounded : Icons.directions_car_rounded),
                    const Spacer(),
                    IconButton(
                      key: const ValueKey('viewer-close'),
                      tooltip: s['close'],
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: Brand.text, size: 28),
                    ),
                  ],
                ),
                Expanded(
                  child: Row(
                    children: [
                      if (size.width >= 640) arrow(Icons.chevron_left_rounded, ltr ? -1 : 1, 'viewer-left'),
                      Expanded(
                        child: GestureDetector(
                          onHorizontalDragEnd: (d) {
                            final v = d.primaryVelocity ?? 0;
                            if (v.abs() > 100) _step((v < 0) == ltr ? 1 : -1);
                          },
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: InteractiveViewer(
                              key: ValueKey(shot.asset),
                              maxScale: 3,
                              child: Center(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(shot.phone ? 28 : 16),
                                  child: Hero(
                                    tag: _i == widget.start && widget.heroTag != null ? widget.heroTag! : 'viewer-${shot.asset}',
                                    child: Image.asset(shot.asset, fit: BoxFit.contain),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (size.width >= 640) arrow(Icons.chevron_right_rounded, ltr ? 1 : -1, 'viewer-right'),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Column(
                    children: [
                      Text(
                        s['g_${shot.id}_t'],
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.text),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s['g_${shot.id}_d'],
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15, color: Brand.text2, height: 1.5),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${_i + 1} / ${widget.shots.length}',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 12, color: Brand.text3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================ shared

/// Horizontal rail that bleeds to the screen edge, with arrow buttons on wide screens.
class _Rail extends StatefulWidget {
  final double height;
  final int itemCount;
  final Widget Function(int) itemBuilder;
  const _Rail({super.key, required this.height, required this.itemCount, required this.itemBuilder});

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
    return Column(
      children: [
        rail,
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _ArrowBtn(icon: Icons.arrow_back_rounded, onTap: () => _by(-520)),
            const SizedBox(width: 12),
            _ArrowBtn(icon: Icons.arrow_forward_rounded, onTap: () => _by(520)),
          ],
        ),
      ],
    );
  }
}

class _ArrowBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _ArrowBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    style: IconButton.styleFrom(
      backgroundColor: Brand.surfaceHi,
      side: const BorderSide(color: Brand.stroke),
    ),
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
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 12,
      children: [
        PrimaryButton(label: s['cta_get'], icon: Icons.arrow_forward_rounded, onTap: () => getApp(context, from)),
        GhostButton(label: s['cta_buy_wa'], icon: Icons.chat_rounded, onTap: () => openWhatsApp(context, from)),
      ],
    );
  }
}
