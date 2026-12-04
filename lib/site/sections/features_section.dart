// Feature explorer: every verified feature, by category, each presented as its own product panel.
import 'package:flutter/material.dart';

import '../analytics.dart';
import '../art.dart';
import '../brand.dart';
import '../features.dart';
import '../i18n.dart';
import '../nav.dart';
import '../widgets.dart';

class FeaturesSection extends StatefulWidget {
  const FeaturesSection({super.key});

  @override
  State<FeaturesSection> createState() => _FeaturesSectionState();
}

class _FeaturesSectionState extends State<FeaturesSection> {
  String _cat = categories.first.id;
  String _feature = featuresIn(categories.first.id).first.id;

  void _pickCategory(String id) {
    if (id == _cat) return;
    track('feature_category_select', {'category': id});
    setState(() {
      _cat = id;
      _feature = featuresIn(id).first.id;
    });
    track('feature_view', {'feature': _feature, 'category': id});
  }

  void _pickFeature(String id) {
    if (id == _feature) return;
    track('feature_view', {'feature': id, 'category': _cat});
    setState(() => _feature = id);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final list = featuresIn(_cat);
    final f = list.firstWhere((e) => e.id == _feature, orElse: () => list.first);
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['ft_kicker'], title: s['ft_title'], sub: s['ft_sub'])),
        const SizedBox(height: 44),
        Reveal(child: _CategoryTabs(selected: _cat, onPick: _pickCategory)),
        const SizedBox(height: 22),
        Reveal(
          child: AnimatedSwitcher(
            duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(position: Tween(begin: const Offset(0, 0.025), end: Offset.zero).animate(a), child: child),
            ),
            layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?cur]),
            child: _Spotlight(key: ValueKey(f.id), feature: f),
          ),
        ),
        const SizedBox(height: 18),
        _FeatureRail(features: list, selected: f.id, onPick: _pickFeature),
      ]),
    );
  }
}

class _CategoryTabs extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onPick;
  const _CategoryTabs({required this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final chips = [
      for (final c in categories)
        _Chip(
          key: ValueKey('cat-${c.id}'),
          label: s['cat_${c.id}'],
          icon: c.icon,
          count: featuresIn(c.id).length,
          selected: c.id == selected,
          onTap: () => onPick(c.id),
        ),
    ];
    // wide screens: every category visible; phones: one swipeable row
    if (MediaQuery.sizeOf(context).width >= 900) return Wrap(spacing: 10, runSpacing: 10, children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [for (final c in chips) Padding(padding: const EdgeInsetsDirectional.only(end: 10), child: c)]),
    );
  }
}

class _Chip extends StatefulWidget {
  final String label;
  final IconData icon;
  final int? count;
  final bool selected;
  final VoidCallback onTap;
  const _Chip({super.key, required this.label, required this.icon, required this.selected, required this.onTap, this.count});

  @override
  State<_Chip> createState() => _ChipState();
}

class _ChipState extends State<_Chip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return Semantics(
      button: true,
      selected: sel,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              color: sel ? Brand.neon.withValues(alpha: 0.12) : Colors.white.withValues(alpha: _hover ? 0.07 : 0.035),
              border: Border.all(color: sel ? Brand.neon.withValues(alpha: 0.6) : Brand.stroke),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(widget.icon, size: 17, color: sel ? Brand.neon : Brand.text2),
              const SizedBox(width: 8),
              Text(widget.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: sel ? Brand.text : Brand.text2)),
              if (widget.count != null) ...[
                const SizedBox(width: 8),
                Text('${widget.count}', style: TextStyle(fontSize: 12, color: sel ? Brand.neon : Brand.text3, fontFamily: 'Inter')),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// The big product panel for one feature.
class _Spotlight extends StatelessWidget {
  final Feature feature;
  const _Spotlight({super.key, required this.feature});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final f = feature;
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 900;
    final dev = f.avail == Avail.inDevelopment;

    final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: Brand.neon.withValues(alpha: 0.1)),
          child: Icon(f.icon, color: Brand.neon, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(s['f_${f.id}_n'], style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Brand.text2))),
      ]),
      const SizedBox(height: 20),
      Text(s['f_${f.id}_h'], style: TextStyle(fontSize: w < 640 ? 26 : 34, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -0.8, color: Brand.text)),
      const SizedBox(height: 14),
      Text(s['f_${f.id}_b'], style: const TextStyle(fontSize: 16, height: 1.65, color: Brand.text2)),
      const SizedBox(height: 22),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Colors.white.withValues(alpha: 0.03),
          border: BorderDirectional(start: BorderSide(color: Brand.neon.withValues(alpha: 0.7), width: 2)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s['ft_scenario'].toUpperCase(), style: const TextStyle(fontSize: 11, letterSpacing: 2, color: Brand.neon, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(s['f_${f.id}_s'], style: const TextStyle(fontSize: 15, height: 1.55, color: Brand.text, fontStyle: FontStyle.italic)),
        ]),
      ),
      const SizedBox(height: 22),
      Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
        dev
            ? Pill(s['badge_dev'], color: Brand.amber, icon: Icons.construction_rounded)
            : Pill(s['badge_premium'], icon: Icons.workspace_premium_rounded),
        if (!dev) GhostButton(label: s['cta_premium'], compact: true, icon: Icons.lock_open_rounded, onTap: () => unlockPremium(context, 'feature_${f.id}')),
      ]),
    ]);

    final visual = _FeatureVisual(feature: f);

    return Glass(
      key: ValueKey('spot-${f.id}'),
      radius: 30,
      padding: EdgeInsets.all(w < 640 ? 20 : 36),
      child: wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(flex: 5, child: copy),
              const SizedBox(width: 40),
              Expanded(flex: 6, child: SizedBox(height: 480, child: visual)),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [SizedBox(height: f.shot != null && f.phone ? 420 : 280, child: visual), const SizedBox(height: 26), copy]),
    );
  }
}

class _FeatureVisual extends StatelessWidget {
  final Feature feature;
  const _FeatureVisual({required this.feature});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final f = feature;
    final label = s['f_${f.id}_n'];
    final isShot = f.shot != null;
    final tag = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(isShot ? Icons.photo_camera_rounded : Icons.brush_rounded, size: 11, color: Brand.text3),
        const SizedBox(width: 5),
        Text(isShot ? s['ft_shot'] : s['ft_illustration'], style: const TextStyle(fontSize: 10.5, color: Brand.text3)),
      ]),
    );
    Widget content;
    if (f.shot != null && f.phone) {
      content = LayoutBuilder(builder: (_, c) {
        final pw = (c.maxHeight * 0.92 * 1080 / 2340).clamp(150.0, 260.0);
        return Stack(alignment: Alignment.center, children: [
          const Glow(size: 420, opacity: 0.14),
          if (f.art != Art.none && c.maxWidth > 520)
            PositionedDirectional(start: 0, top: c.maxHeight * 0.2, width: c.maxWidth * 0.32, height: c.maxHeight * 0.45, child: Opacity(opacity: 0.85, child: ArtView(f.art, icon: f.icon))),
          PhoneFrame(asset: f.shot!, width: pw, label: label),
        ]);
      });
    } else if (f.shot != null) {
      final aspect = f.shot!.contains('home-tall') ? 1086 / 1448 : 1448 / 1086;
      // the tag sits inside the photo
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: aspect < 1 ? 330 : 640),
          child: Stack(children: [
            DisplayShot(asset: f.shot!, aspect: aspect, label: label),
            PositionedDirectional(end: 10, bottom: 10, child: tag),
          ]),
        ),
      );
    } else {
      content = Stack(fit: StackFit.expand, children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: RadialGradient(colors: [Brand.neon.withValues(alpha: 0.07), Brand.bg1], radius: 0.9),
            border: Border.all(color: Brand.stroke),
          ),
        ),
        Padding(padding: const EdgeInsets.all(28), child: ArtView(f.art, icon: f.icon)),
      ]);
    }
    return Stack(children: [
      Positioned.fill(child: content),
      PositionedDirectional(end: 10, bottom: 10, child: tag),
    ]);
  }
}

class _FeatureRail extends StatelessWidget {
  final List<Feature> features;
  final String selected;
  final ValueChanged<String> onPick;
  const _FeatureRail({required this.features, required this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final f in features)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: _Chip(key: ValueKey('feat-${f.id}'), label: s['f_${f.id}_n'], icon: f.icon, selected: f.id == selected, onTap: () => onPick(f.id)),
          ),
      ]),
    );
  }
}
