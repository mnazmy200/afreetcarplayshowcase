// Pricing: free trial + EGP plans, Lifetime best value, per-plan WhatsApp purchase with analytics,
// "Unlock Premium" CTAs, no online-payment UI, Arabic, mobile.
import 'package:afreetcarplayshowcase/internal_testing/internal_testing_client.dart';
import 'package:afreetcarplayshowcase/open_url.dart';
import 'package:afreetcarplayshowcase/site/analytics.dart';
import 'package:afreetcarplayshowcase/site/brand.dart';
import 'package:afreetcarplayshowcase/whatsapp.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

class _ItClient implements InternalTestingClient {
  @override
  bool get configured => true;
  @override
  String? get lastTicket => null;
  @override
  Future<InternalTestingCapacity?> capacity() async => const InternalTestingCapacity(capacity: 100, available: 50, expiryDays: 30);
  @override
  Future<InternalTestingOutcome> submit({required String email, required String locale}) async => InternalTestingOutcome.queued;
  @override
  Future<bool> invitationSent(String ticket) async => false;
}

Finder inPlan(String plan, Finder f) => find.descendant(of: find.byKey(ValueKey('plan-$plan')), matching: f);

Future<void> openPricing(WidgetTester tester, {Size size = const Size(1400, 1000), bool arabic = false}) async {
  await openSite(tester, size: size, arabic: arabic);
  await bringIntoView(tester, find.byKey(const ValueKey('plan-month')));
}

void main() {
  late List<String> opened;
  late List<(String, Map<String, Object?>)> events;
  setUp(() {
    internalTestingClient = _ItClient();
    Offer.clock = () => DateTime.utc(2026, 12, 10, 12);
    opened = [];
    openExternalUrl = opened.add;
    events = [];
    analyticsSink = (e, p) => events.add((e, p));
  });

  test('every WhatsApp link is the business chat link, in both languages and for every plan', () {
    const link = 'https://wa.me/message/ULETUUHL4WXYI1';
    expect(whatsappUrl('en'), link);
    expect(whatsappUrl('ar'), link);
    expect(whatsappPlanUrl('en', plan: 'Lifetime', price: '999 EGP'), link);
    expect(whatsappPlanUrl('ar', plan: 'مدى الحياة', price: '999 جنيه'), link);
  });

  test('discounts: original prices are higher and the percent off is right', () {
    expect([for (final p in Plan.values) p.was], [199, 999, 1999]);
    expect([for (final p in Plan.values) p.off], [50, 50, 50]);
  });

  testWidgets('every plan shows its struck-through original price', (tester) async {
    await openPricing(tester);
    expect(find.byKey(const ValueKey('was-life')), findsOneWidget);
    expect(find.text('1999 EGP'), findsWidgets);
    expect(find.text('50% OFF'), findsWidgets);
  });

  testWidgets('limited-time banner counts down to the sale end', (tester) async {
    await openPricing(tester);
    expect(find.byKey(const ValueKey('sale-banner')), findsOneWidget);
    // 10 Dec 12:00 UTC -> 31 Dec 21:59:59 UTC = 21 days 09:59:59
    expect(find.text('21'), findsWidgets);
    expect(find.text('59'), findsWidgets);
  });

  testWidgets('after the sale ends: no banner, no struck-through prices, plain prices stay', (tester) async {
    Offer.clock = () => DateTime.utc(2027, 1, 1);
    await openPricing(tester);
    expect(find.byKey(const ValueKey('sale-banner')), findsNothing);
    expect(find.byKey(const ValueKey('was-life')), findsNothing);
    expect(find.text('50% OFF'), findsNothing);
    expect(inPlan('life', find.text('999 EGP')), findsOneWidget);
  });

  test('prices come from Offer', () {
    expect([Offer.monthly, Offer.yearly, Offer.lifetime], [99, 499, 999]);
    expect(Offer.money(999, 'en'), '999 EGP');
    expect(Offer.money(999, 'ar'), '999 جنيه');
  });

  testWidgets('trial + three EGP plans; Lifetime is the highlighted best value', (tester) async {
    await openPricing(tester);
    expect(inPlan('trial', find.text('24 hours')), findsOneWidget);
    expect(inPlan('month', find.text('99 EGP')), findsOneWidget);
    expect(inPlan('month', find.text('/ month')), findsOneWidget);
    expect(inPlan('year', find.text('499 EGP')), findsOneWidget);
    expect(inPlan('year', find.text('About 42 EGP a month - under 1.5 EGP a day.')), findsOneWidget);
    expect(inPlan('life', find.text('999 EGP')), findsOneWidget);
    expect(inPlan('life', find.text('one payment')), findsOneWidget);
    expect(inPlan('life', find.text('Best value')), findsOneWidget);
    expect(find.text('Best value'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every plan has its own buy button: WhatsApp + purchase_initiated event', (tester) async {
    await openPricing(tester);
    for (final (plan, price) in [('month', 99), ('year', 499), ('life', 999)]) {
      await tapCentered(tester, find.byKey(ValueKey('buy-$plan')));
      final e = events.lastWhere((e) => e.$1 == 'purchase_initiated');
      expect(e.$2['plan'], plan);
      expect(e.$2['price'], price);
      expect(e.$2['channel'], 'whatsapp');
    }
    expect(opened, List.filled(3, whatsappUrl('en')));
  });

  testWidgets('free-trial CTA goes to the Internal Testing form, not to a payment', (tester) async {
    await openPricing(tester);
    await tester.tap(find.byKey(const ValueKey('pricing-trial-cta')));
    await frames(tester, 40);
    expect(opened, isEmpty);
    expect(tester.getRect(find.byKey(const ValueKey('it-submit'))).top, inInclusiveRange(0, 1000), reason: 'scrolled to the form');
    expect(events.any((e) => e.$1 == 'hero_cta_click' && e.$2['location'] == 'pricing_trial'), isTrue);
  });

  testWidgets('"Unlock Premium" (final CTA) scrolls to pricing and is tracked', (tester) async {
    await openSite(tester);
    await bringIntoView(tester, find.byKey(const ValueKey('final-premium')));
    await tester.tap(find.byKey(const ValueKey('final-premium')));
    await frames(tester, 40);
    expect(events.any((e) => e.$1 == 'premium_cta_click' && e.$2['location'] == 'final'), isTrue);
    expect(tester.getRect(find.text('Try everything. Then keep it.')).top, inInclusiveRange(0, 1000));
  });

  testWidgets('hero "Get AFREET DRIVE" scrolls to the Internal Testing form', (tester) async {
    await openSite(tester);
    await tester.tap(find.byKey(const ValueKey('hero-get')));
    await frames(tester, 40);
    expect(events.any((e) => e.$1 == 'hero_cta_click' && e.$2['location'] == 'hero'), isTrue);
    expect(tester.getRect(find.byKey(const ValueKey('it-submit'))).top, inInclusiveRange(0, 1000));
  });

  testWidgets('no online-payment UI or wording anywhere on the page', (tester) async {
    await openSite(tester);
    for (final w in ['Credit card', 'Pay now', 'Checkout', 'Visa', 'PayPal']) {
      expect(find.textContaining(w), findsNothing);
    }
  });

  testWidgets('Arabic: RTL, prices in جنيه, Egyptian Arabic billing words and CTAs', (tester) async {
    await openPricing(tester, arabic: true);
    expect(Directionality.of(tester.element(find.byKey(const ValueKey('plan-life')))), TextDirection.rtl);
    expect(inPlan('life', find.text('999 جنيه')), findsOneWidget);
    expect(inPlan('life', find.text('دفعة واحدة')), findsOneWidget);
    expect(inPlan('life', find.text('خد مدى الحياة')), findsOneWidget);
    expect(inPlan('month', find.text('/ شهر')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile (360 px): one column, Lifetime listed first, no overflow', (tester) async {
    await openPricing(tester, size: const Size(360, 780));
    Rect rect(String k) => tester.getRect(find.byKey(ValueKey(k)));
    expect(rect('plan-life').top, lessThan(rect('plan-month').top));
    // widths are measured once each card has scrolled in and its 3D morph-in has finished
    Future<double> width(String k) async {
      await bringIntoView(tester, find.byKey(ValueKey(k)));
      await frames(tester, 12);
      return rect(k).width;
    }

    expect(await width('plan-life'), closeTo(await width('plan-month'), 0.5));
    expect(tester.takeException(), isNull);
  });
}
