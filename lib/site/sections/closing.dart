// FAQ, final call to action and footer.
import 'package:flutter/material.dart';

import '../analytics.dart';
import '../brand.dart';
import '../i18n.dart';
import '../nav.dart';
import '../widgets.dart';

class FaqSection extends StatelessWidget {
  const FaqSection({super.key});

  /// Display order.
  static const order = [1, 2, 3, 10, 11, 4, 5, 6, 13, 12, 7, 8, 9];

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final prices = {
      'm': Offer.money(Offer.monthly, s.lang),
      'y': Offer.money(Offer.yearly, s.lang),
      'l': Offer.money(Offer.lifetime, s.lang),
    };
    return Section(
      maxWidth: 880,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['faq_kicker'], title: s['faq_title'], center: true)),
        const SizedBox(height: 44),
        for (final i in order)
          Reveal(child: _FaqItem(index: i, q: s['q$i'], a: s.f('a$i', prices))),
      ]),
    );
  }
}

class _FaqItem extends StatefulWidget {
  final int index;
  final String q, a;
  const _FaqItem({required this.index, required this.q, required this.a});

  @override
  State<_FaqItem> createState() => _FaqItemState();
}

class _FaqItemState extends State<_FaqItem> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Brand.stroke))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            button: true,
            expanded: _open,
            child: InkWell(
              key: ValueKey('faq-${widget.index}'),
              onTap: () {
                if (!_open) track('faq_open', {'q': widget.index});
                setState(() => _open = !_open);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 4),
                child: Row(children: [
                  Expanded(child: Text(widget.q, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w600, color: Brand.text))),
                  const SizedBox(width: 16),
                  AnimatedRotation(
                    turns: _open ? 0.125 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(Icons.add_rounded, color: _open ? Brand.neon : Brand.text2),
                  ),
                ]),
              ),
            ),
          ),
          AnimatedSize(
            duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 40, 24),
                    child: Text(widget.a, style: const TextStyle(fontSize: 15.5, height: 1.65, color: Brand.text2)),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ]),
      );
}

class FinalCta extends StatelessWidget {
  const FinalCta({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    return Section(
      child: Reveal(
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          const Positioned.fill(child: OverflowBox(minWidth: 0, minHeight: 0, maxWidth: 760, maxHeight: 760, child: Glow(size: 760, opacity: 0.12))),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(children: [
              const LogoMark(size: 64),
              const SizedBox(height: 28),
              Text(s['fin_title'],
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: w < 640 ? 32 : 52, height: 1.1, fontWeight: FontWeight.w800, letterSpacing: -1.5, color: Brand.text)),
              const SizedBox(height: 16),
              Text(s.f('fin_sub', {'price': Offer.money(Offer.lifetime, s.lang)}), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, color: Brand.text2)),
              const SizedBox(height: 34),
              Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 12, children: [
                PrimaryButton(key: const ValueKey('final-get'), label: s['cta_get'], icon: Icons.arrow_forward_rounded, onTap: () => getApp(context, 'final')),
                GhostButton(key: const ValueKey('final-premium'), label: s['cta_premium'], icon: Icons.lock_open_rounded, onTap: () => unlockPremium(context, 'final')),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class Footer extends StatelessWidget {
  const Footer({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 80),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Brand.stroke))),
      child: Section(
        top: 40,
        bottom: 120,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 24, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const Wordmark(size: 26),
            Text(s['tagline'], style: const TextStyle(color: Brand.text2, fontSize: 14)),
          ]),
          const SizedBox(height: 24),
          Wrap(spacing: 22, runSpacing: 10, children: [
            for (final (id, k) in navItems)
              InkWell(onTap: () => SiteNav.goTo(context, id), child: Text(s[k], style: const TextStyle(color: Brand.text2, fontSize: 14))),
            InkWell(onTap: () => openWhatsApp(context, 'footer'), child: Text(s['foot_support'], style: const TextStyle(color: Brand.neon, fontSize: 14))),
          ]),
          const SizedBox(height: 28),
          Text(s['foot_tm'], style: const TextStyle(color: Brand.text3, fontSize: 12, height: 1.5)),
          const SizedBox(height: 6),
          Text(s['foot_rights'], style: const TextStyle(color: Brand.text3, fontSize: 12)),
        ]),
      ),
    );
  }
}
