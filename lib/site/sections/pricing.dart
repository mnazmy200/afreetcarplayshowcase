// Pricing: free 24-hour trial + Monthly / Yearly / Lifetime licenses (prices from Offer), bought on
// WhatsApp (the site takes no payments), then the real activation steps.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../open_url.dart';
import '../../whatsapp.dart';
import '../analytics.dart';
import '../brand.dart';
import '../i18n.dart';
import '../nav.dart';
import '../widgets.dart';

class PricingSection extends StatelessWidget {
  const PricingSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['pr_kicker'], title: s['pr_title'], sub: s['pr_sub'], center: true)),
        SizedBox(height: Offer.saleOn ? 36 : 52),
        if (Offer.saleOn) ...[const Reveal(child: Center(child: _SaleBanner())), const SizedBox(height: 28)],
        LayoutBuilder(builder: (_, c) {
          final cols = c.maxWidth >= 1080 ? 4 : (c.maxWidth >= 620 ? 2 : 1);
          const gap = 16.0;
          final cw = (c.maxWidth - gap * (cols - 1)) / cols;
          final cards = <Widget>[
            const _TrialCard(),
            // one column (phones): lead with the best-value plan
            for (final p in cols == 1 ? Plan.values.reversed : Plan.values) _PlanCard(plan: p),
          ];
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final (i, card) in cards.indexed) SizedBox(width: cw, child: Reveal(delay: Duration(milliseconds: 80 * i), child: card)),
          ]);
        }),
        const SizedBox(height: 22),
        Reveal(
          child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.verified_user_outlined, size: 16, color: Brand.text3)),
            const SizedBox(width: 8),
            Flexible(child: Text(s['pr_pay'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, height: 1.5, color: Brand.text3))),
          ]),
        ),
        const SizedBox(height: 16),
        Center(
          child: GhostButton(
            key: const ValueKey('pricing-whatsapp-cta'),
            label: s['ea_whatsapp'],
            icon: Icons.chat_rounded,
            compact: true,
            onTap: () => openWhatsApp(context, 'pricing'),
          ),
        ),
        const SizedBox(height: 80),
        const Reveal(child: _Activation()),
      ]),
    );
  }
}

class _TrialCard extends StatelessWidget {
  const _TrialCard();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return _CardShell(
      key: const ValueKey('plan-trial'),
      highlight: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s['pr_trial_t'], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Brand.text)),
        const SizedBox(height: 18),
        Text(s['pr_trial_p'], style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: -1.5, color: Brand.text)),
        const SizedBox(height: 4),
        Text(s['pr_trial_sub'], style: const TextStyle(fontSize: 13, color: Brand.text3)),
        const SizedBox(height: 18),
        Text(s['pr_trial_d'], style: const TextStyle(fontSize: 14.5, height: 1.55, color: Brand.text2)),
        const SizedBox(height: 24),
        GhostButton(key: const ValueKey('pricing-trial-cta'), label: s['pr_trial_cta'], expand: true, onTap: () => getApp(context, 'pricing_trial')),
      ]),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final Plan plan;
  const _PlanCard({required this.plan});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final best = plan == Plan.lifetime;
    final name = s['plan_${plan.id}'];
    final price = Offer.money(plan.price, s.lang);
    final per = s[switch (plan) { Plan.month => 'per_month', Plan.year => 'per_year', Plan.lifetime => 'per_life' }];
    final value = switch (plan) {
      Plan.month => s['value_month'],
      Plan.year => s.f('value_year', {'m': Offer.money((Offer.yearly / 12).round(), s.lang), 'd': Offer.perDay(Offer.yearly, s.lang)}),
      Plan.lifetime => s.f('value_life', {'n': (Offer.lifetime / Offer.monthly).round().toString()}),
    };
    void buy() {
      track('purchase_initiated', {'plan': plan.id, 'price': plan.price, 'currency': 'EGP', 'channel': 'whatsapp'});
      openExternalUrl(whatsappPlanUrl(s.lang, plan: name, price: price));
    }

    return _CardShell(
      key: ValueKey('plan-${plan.id}'),
      highlight: best,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Brand.text))),
          if (best) Pill(s['best'], icon: Icons.star_rounded, color: Brand.gold),
        ]),
        const SizedBox(height: 18),
        if (Offer.saleOn) ...[
          Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(
              Offer.money(plan.was, s.lang),
              key: ValueKey('was-${plan.id}'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Brand.text3, decoration: TextDecoration.lineThrough, decorationColor: Brand.red, decorationThickness: 2),
            ),
            Pill(s.lang == 'ar' ? 'خصم ${plan.off}%' : '${plan.off}% OFF', color: Brand.red),
          ]),
          const SizedBox(height: 6),
        ],
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(price, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: -1.5, color: best ? Brand.gold : Brand.text)),
        ),
        const SizedBox(height: 4),
        Text(per, style: const TextStyle(fontSize: 13, color: Brand.text3)),
        const SizedBox(height: 18),
        Text(value, style: const TextStyle(fontSize: 14.5, height: 1.55, color: Brand.text2)),
        const SizedBox(height: 16),
        for (final k in ['pf_all', 'pf_auto', 'pf_upd', 'pf_move', 'pf_support'])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Icon(Icons.check_rounded, size: 16, color: best ? Brand.gold : Brand.text2),
              const SizedBox(width: 8),
              Expanded(child: Text(s[k], style: const TextStyle(fontSize: 13.5, color: Brand.text2))),
            ]),
          ),
        const SizedBox(height: 16),
        best
            ? PrimaryButton(key: ValueKey('buy-${plan.id}'), label: s['plan_cta_${plan.id}'], icon: Icons.arrow_forward_rounded, expand: true, onTap: buy)
            : GhostButton(key: ValueKey('buy-${plan.id}'), label: s['plan_cta_${plan.id}'], expand: true, onTap: buy),
      ]),
    );
  }
}

/// "Limited-time offer" banner with a live countdown to Offer.saleEnds.
class _SaleBanner extends StatefulWidget {
  const _SaleBanner();

  @override
  State<_SaleBanner> createState() => _SaleBannerState();
}

class _SaleBannerState extends State<_SaleBanner> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final left = Offer.saleLeft;
    String two(int n) => n.toString().padLeft(2, '0');
    final units = [
      (left.inDays, s['sale_d']),
      (left.inHours % 24, s['sale_h']),
      (left.inMinutes % 60, s['sale_m']),
      (left.inSeconds % 60, s['sale_s']),
    ];
    return Container(
      key: const ValueKey('sale-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Brand.red.withValues(alpha: 0.08),
        border: Border.all(color: Brand.red.withValues(alpha: 0.45)),
      ),
      child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 18, runSpacing: 12, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.local_fire_department_rounded, size: 20, color: Brand.red),
          const SizedBox(width: 8),
          Flexible(child: Text(s['sale_t'], style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Brand.text))),
        ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, (v, u)) in units.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Container(
              constraints: const BoxConstraints(minWidth: 46),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(10)),
              child: Column(children: [
                Text(two(v), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Brand.text, fontFeatures: [FontFeature.tabularFigures()])),
                Text(u, style: const TextStyle(fontSize: 10.5, color: Brand.text3)),
              ]),
            ),
          ],
        ]),
      ]),
    );
  }
}

class _CardShell extends StatefulWidget {
  final Widget child;
  final bool highlight;
  const _CardShell({super.key, required this.child, required this.highlight});

  @override
  State<_CardShell> createState() => _CardShellState();
}

class _CardShellState extends State<_CardShell> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final hi = widget.highlight;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hover ? -6 : 0, 0),
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: hi ? [Brand.gold.withValues(alpha: 0.12), Brand.neonDeep.withValues(alpha: 0.10)] : [Colors.white.withValues(alpha: 0.05), Colors.white.withValues(alpha: 0.015)],
          ),
          border: Border.all(color: hi ? Brand.gold.withValues(alpha: 0.7) : (_hover ? Brand.strokeHi : Brand.stroke), width: hi ? 1.4 : 1),
          boxShadow: [
            if (hi || _hover) BoxShadow(color: (hi ? Brand.gold : Colors.black).withValues(alpha: hi ? (_hover ? 0.22 : 0.12) : 0.4), blurRadius: 50, spreadRadius: -12, offset: const Offset(0, 18)),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}

class _Activation extends StatelessWidget {
  const _Activation();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    const steps = [(Icons.download_rounded, 'act_1'), (Icons.timer_outlined, 'act_2'), (Icons.chat_rounded, 'act_3'), (Icons.key_rounded, 'act_4')];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Heading(kicker: s['act_kicker'], title: s['act_title'], center: true),
      const SizedBox(height: 36),
      LayoutBuilder(builder: (_, c) {
        final cols = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 560 ? 2 : 1);
        const gap = 14.0;
        final cw = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final (i, (icon, k)) in steps.indexed)
            SizedBox(
              width: cw,
              child: Glass(
                padding: const EdgeInsets.all(22),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text('0${i + 1}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Brand.neon, fontFamily: 'Inter')),
                    const Spacer(),
                    Icon(icon, size: 20, color: Brand.text2),
                  ]),
                  const SizedBox(height: 16),
                  Text(s['${k}_t'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Brand.text)),
                  const SizedBox(height: 6),
                  Text(s['${k}_d'], style: const TextStyle(fontSize: 14, height: 1.5, color: Brand.text2)),
                ]),
              ),
            ),
        ]);
      }),
    ]);
  }
}
