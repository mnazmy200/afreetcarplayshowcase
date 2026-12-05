// Navigation: top bar, mobile menu, sticky purchase bar and in-page scrolling.
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../open_url.dart';
import '../whatsapp.dart';
import 'analytics.dart';
import 'brand.dart';
import 'i18n.dart';
import 'widgets.dart';

/// Lets any widget scroll the page to a section ('features', 'gallery', 'pricing', 'get', ...).
class SiteNav extends InheritedWidget {
  final void Function(String id) go;
  const SiteNav({super.key, required this.go, required super.child});

  static void goTo(BuildContext c, String id) => c.dependOnInheritedWidgetOfExactType<SiteNav>()?.go(id);

  @override
  bool updateShouldNotify(SiteNav old) => false;
}

/// The two conversion actions, tracked the same way everywhere.
void getApp(BuildContext c, String from) {
  track('hero_cta_click', {'cta': 'get', 'location': from});
  SiteNav.goTo(c, 'get');
}

void unlockPremium(BuildContext c, String from) {
  track('premium_cta_click', {'location': from});
  SiteNav.goTo(c, 'pricing');
}

void openWhatsApp(BuildContext c, String from) {
  track('support_click', {'channel': 'whatsapp', 'location': from});
  openExternalUrl(whatsappUrl(S.of(c).lang));
}

const navItems = [('auto', 'nav_auto'), ('features', 'nav_features'), ('gallery', 'nav_gallery'), ('pricing', 'nav_pricing'), ('faq', 'nav_faq'), ('support', 'nav_support')];

class NavBar extends StatelessWidget {
  final bool solid;
  const NavBar({super.key, required this.solid});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 1280; // 7 links + language + CTA need the room
    final pad = w < 640 ? 16.0 : 32.0;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: solid ? 20 : 0, sigmaY: solid ? 20 : 0),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          height: 68,
          padding: EdgeInsets.symmetric(horizontal: pad),
          decoration: BoxDecoration(
            color: solid ? Brand.bg0.withValues(alpha: 0.72) : Colors.transparent,
            border: Border(bottom: BorderSide(color: solid ? Brand.stroke : Colors.transparent)),
          ),
          child: Row(children: [
            Semantics(
              link: true,
              label: 'AFREET DRIVE',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(onTap: () => SiteNav.goTo(context, 'top'), child: Wordmark(size: w < 400 ? 24 : 28)),
              ),
            ),
            const Spacer(),
            if (wide)
              for (final (id, key) in navItems) _NavLink(label: s[key], onTap: () => SiteNav.goTo(context, id)),
            if (wide) const SizedBox(width: 12),
            _NavLink(
              label: s['lang'],
              onTap: () {
                track('lang_switch', {'to': s.ar ? 'en' : 'ar'});
                s.toggle();
              },
              key: const ValueKey('lang-toggle'),
            ),
            const SizedBox(width: 8),
            if (w >= 520) PrimaryButton(label: s['cta_get'], compact: true, onTap: () => getApp(context, 'nav')),
            if (!wide)
              IconButton(
                tooltip: s['menu'],
                icon: const Icon(Icons.menu_rounded, color: Brand.text),
                onPressed: () => _openMenu(context),
              ),
          ]),
        ),
      ),
    );
  }

  void _openMenu(BuildContext context) {
    final s = S.of(context);
    final nav = context.getInheritedWidgetOfExactType<SiteNav>();
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: s['close'],
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, _) => Align(
        alignment: Alignment.topCenter,
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(color: Brand.bg2, borderRadius: BorderRadius.circular(24), border: Border.all(color: Brand.stroke)),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Wordmark(size: 24),
                const Spacer(),
                IconButton(tooltip: s['close'], icon: const Icon(Icons.close_rounded, color: Brand.text), onPressed: () => Navigator.pop(ctx)),
              ]),
              const SizedBox(height: 8),
              for (final (id, key) in navItems)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.pop(ctx);
                    nav?.go(id);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                    child: Text(s[key], style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Brand.text)),
                  ),
                ),
              const SizedBox(height: 12),
              PrimaryButton(
                label: s['cta_get'],
                expand: true,
                onTap: () {
                  Navigator.pop(ctx);
                  track('hero_cta_click', {'cta': 'get', 'location': 'menu'});
                  nav?.go('get');
                },
              ),
            ]),
          ),
        ),
      ),
      transitionBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0, -0.04), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child),
      ),
    );
  }
}

class _NavLink extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  const _NavLink({super.key, required this.label, required this.onTap});

  @override
  State<_NavLink> createState() => _NavLinkState();
}

class _NavLinkState extends State<_NavLink> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) => Semantics(
        link: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 160),
                style: DefaultTextStyle.of(context).style.copyWith(fontSize: 14, fontWeight: FontWeight.w500, color: _hover ? Brand.neon : Brand.text2),
                child: Text(widget.label),
              ),
            ),
          ),
        ),
      );
}

/// Bottom purchase bar shown after the hero on phones and tablets.
class StickyBuyBar extends StatelessWidget {
  final bool visible;
  const StickyBuyBar({super.key, required this.visible});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AnimatedSlide(
      offset: Offset(0, visible ? 0 : 1.4),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Glass(
            blur: true,
            radius: 22,
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
            child: Row(children: [
              Expanded(
                child: Text(s.f('bar_text', {'price': Offer.money(Offer.lifetime, s.lang)}),
                    maxLines: 2, style: const TextStyle(fontSize: 13, height: 1.3, color: Brand.text, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 10),
              PrimaryButton(key: const ValueKey('bar-get'), label: s['cta_get'], compact: true, onTap: () => getApp(context, 'sticky_bar')),
            ]),
          ),
        ),
      ),
    );
  }
}
