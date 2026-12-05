// =============================================================================================
//  AFREET DRIVE - product showcase (Flutter Web, English + Arabic)
// ---------------------------------------------------------------------------------------------
//  Stand-alone site, not part of the app. Structure:
//    lib/site/brand.dart        colours, breakpoints, prices (Offer) and links
//    lib/site/i18n.dart         all copy, EN + AR (RTL)
//    lib/site/features.dart     verified feature inventory (source of the feature explorer)
//    lib/site/analytics.dart    funnel events -> window.dataLayer + `afreet:analytics` DOM event
//    lib/site/widgets.dart      design system; art.dart drawn illustrations; nav.dart navigation
//    lib/site/sections/         hero, vision, Android Auto, features, gallery, intelligence, safety, compare,
//                               pricing, get (Early Access), internal_testing (Internal Testing),
//                               closing (FAQ, final CTA, footer)
//  Early Access: lib/early_access/ + web/index.html (Turnstile). Configure with
//  --dart-define-from-file=.env  (see .env.example).
//
//    flutter run -d chrome            (or: flutter build web --release)
// =============================================================================================

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';

import 'site/brand.dart';
import 'site/i18n.dart';
import 'site/nav.dart';
import 'site/sections/closing.dart';
import 'site/sections/commerce.dart';
import 'site/sections/compare.dart';
import 'site/sections/features_section.dart';
import 'site/sections/gallery.dart';
import 'site/sections/get.dart';
import 'site/sections/hero.dart';
import 'site/sections/internal_testing.dart';
import 'site/sections/intelligence.dart';
import 'site/sections/pricing.dart';
import 'site/sections/safety.dart';
import 'site/sections/vision.dart';
import 'site/sections/youtube.dart';

/// Egyptian audience: Arabic by default; `?lang=en` opens the English page.
void main() => runApp(ShowcaseApp(initialLang: Uri.base.queryParameters['lang'] == 'en' ? 'en' : 'ar'));

/// Lets mouse and trackpad drag the horizontal rails too. A const instance: a new behavior on every
/// rebuild (e.g. the language toggle) would make Scrollables recreate their positions.
class _DragEverywhere extends MaterialScrollBehavior {
  const _DragEverywhere();

  @override
  Set<PointerDeviceKind> get dragDevices => const {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad, PointerDeviceKind.stylus};
}

class ShowcaseApp extends StatefulWidget {
  /// Starting language. Tests use the English default.
  final String initialLang;
  const ShowcaseApp({super.key, this.initialLang = 'en'});

  @override
  State<ShowcaseApp> createState() => _ShowcaseAppState();
}

class _ShowcaseAppState extends State<ShowcaseApp> {
  late String _lang = widget.initialLang;

  @override
  Widget build(BuildContext context) {
    final ar = _lang == 'ar';
    return Strings(
      lang: _lang,
      toggle: () => setState(() => _lang = ar ? 'en' : 'ar'),
      child: MaterialApp(
        title: ar ? 'عفريت درايف - عربيتك تستاهل شاشة أذكى' : 'AFREET DRIVE - Transform Every Drive Into an Experience',
        debugShowCheckedModeBanner: false,
        scrollBehavior: const _DragEverywhere(),
        theme: ThemeData(
          brightness: Brightness.dark,
          useMaterial3: true,
          fontFamily: Brand.font(_lang),
          fontFamilyFallback: const ['Cairo', 'Inter'],
          scaffoldBackgroundColor: Brand.bg0,
          colorScheme: ColorScheme.fromSeed(seedColor: Brand.neon, brightness: Brightness.dark, surface: Brand.bg1),
          tooltipTheme: const TooltipThemeData(decoration: BoxDecoration(color: Brand.bg2, borderRadius: BorderRadius.all(Radius.circular(8)))),
        ),
        builder: (context, child) => Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr, child: child!),
        home: const ShowcasePage(),
      ),
    );
  }
}

/// Closed Testing (Early Access) sign-up form on the page. Hidden: "Get AFREET DRIVE" buttons go to the
/// Internal Testing form instead. Only the page changes; the Closed Testing backend keeps running.
bool showClosedTesting = false;

/// Sections in page order; ids are the in-page anchors used by navigation.
/// Journey: discover (hero, YouTube, what it is) -> capabilities (Android Auto, features, gallery,
/// intelligence, safety) -> why (compare) -> buy (pricing) -> download -> answers and support.
List<String> get _sections => ['top', 'youtube', 'vision', 'auto', 'features', 'gallery', 'intel', 'safety', 'compare', 'pricing',
      if (showClosedTesting) 'get', 'internal', 'faq', 'support', 'final', 'footer'];

class ShowcasePage extends StatefulWidget {
  const ShowcasePage({super.key});

  @override
  State<ShowcasePage> createState() => _ShowcasePageState();
}

class _ShowcasePageState extends State<ShowcasePage> {
  final _scroll = ScrollController();
  final _keys = {for (final id in _sections) id: GlobalKey(debugLabel: id)};
  bool _solid = false;
  bool _bar = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final p = _scroll.position;
    final solid = p.pixels > 24;
    final bar = p.pixels > 700 && p.pixels < p.maxScrollExtent - 900;
    if (solid != _solid || bar != _bar) {
      setState(() {
        _solid = solid;
        _bar = bar;
      });
    }
  }

  /// Scrolls to a section. Sections are built lazily, so jump towards an unbuilt one first.
  Future<void> _go(String id) async {
    if (!_scroll.hasClients) return;
    if (id == 'get' && !showClosedTesting) id = 'internal';
    final target = _sections.indexOf(id);
    final animate = !reduceMotion(context);
    for (var i = 0; i < 40; i++) {
      final ctx = _keys[id]?.currentContext;
      if (ctx != null && ctx.mounted) {
        await Scrollable.ensureVisible(
          ctx,
          duration: animate ? const Duration(milliseconds: 800) : Duration.zero,
          curve: Curves.easeInOutCubic,
        );
        // sections built during the animation can change the extent above the target:
        // settle exactly on it with short corrections
        for (var k = 0; k < 3; k++) {
          await WidgetsBinding.instance.endOfFrame;
          final c = _keys[id]?.currentContext;
          if (!mounted || c == null || !c.mounted) return;
          final box = c.findRenderObject() as RenderBox?;
          if (box == null || !box.attached) return;
          final top = box.localToGlobal(Offset.zero).dy;
          final atEnd = _scroll.position.pixels >= _scroll.position.maxScrollExtent - 1;
          if (top.abs() < 2 || atEnd) return;
          await Scrollable.ensureVisible(c, duration: animate ? const Duration(milliseconds: 200) : Duration.zero, curve: Curves.easeOutCubic);
        }
        return;
      }
      final built = [for (final (j, s) in _sections.indexed) if (_keys[s]?.currentContext != null) j];
      final down = built.isEmpty || target > built.last;
      final p = _scroll.position;
      final next = (p.pixels + (down ? 1 : -1) * p.viewportDimension).clamp(p.minScrollExtent, p.maxScrollExtent);
      if (next == p.pixels) return;
      _scroll.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
  }

  Widget _section(String id, Widget child) => KeyedSubtree(key: _keys[id], child: child);

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final children = <Widget>[
      _section('top', const HeroSection()),
      _section('youtube', const YouTubeSection()),
      _section('vision', const VisionSection()),
      _section('auto', const AndroidAutoSection()),
      _section('features', const FeaturesSection()),
      _section('gallery', const GallerySection()),
      _section('intel', const IntelligenceSection()),
      _section('safety', const SafetySection()),
      _section('compare', const CompareSection()),
      _section('pricing', const PricingSection()),
      if (showClosedTesting) _section('get', const GetSection()),
      _section('internal', const InternalTestingSection()),
      _section('faq', const FaqSection()),
      _section('support', const SupportSection()),
      _section('final', const FinalCta()),
      _section('footer', const Footer()),
    ];
    return SiteNav(
      go: _go,
      child: Scaffold(
        body: Stack(children: [
          // ambient page lighting
          const Positioned.fill(child: IgnorePointer(child: _PageBackdrop())),
          CustomScrollView(
            controller: _scroll,
            slivers: [SliverList(delegate: SliverChildListDelegate(children, addAutomaticKeepAlives: false))],
          ),
          Positioned(top: 0, left: 0, right: 0, child: NavBar(solid: _solid)),
          if (w < 1100) Positioned(left: 0, right: 0, bottom: 0, child: StickyBuyBar(visible: _bar)),
        ]),
      ),
    );
  }
}

class _PageBackdrop extends StatelessWidget {
  const _PageBackdrop();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Brand.bg0, Brand.bg1, Brand.bg0, Brand.bg1, Brand.bg0]),
        ),
      );
}
