// Pricing section: EGP plans, Yearly highlighted, free-trial primary CTA, WhatsApp secondary CTA.
import 'package:afreetcarplayshowcase/early_access/early_access_client.dart';
import 'package:afreetcarplayshowcase/main.dart';
import 'package:afreetcarplayshowcase/open_url.dart';
import 'package:afreetcarplayshowcase/whatsapp.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoopClient implements EarlyAccessClient {
  int calls = 0;
  @override
  Future<EarlyAccessOutcome> submit({required String email, required String locale}) async {
    calls++;
    return EarlyAccessOutcome.invited;
  }
}

final trialCta = find.byKey(const ValueKey('pricing-trial-cta'));
final whatsappCta = find.byKey(const ValueKey('pricing-whatsapp-cta'));
Finder inPlan(String plan, Finder f) => find.descendant(of: find.byKey(ValueKey('plan-$plan')), matching: f);
final scrollable = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;

Future<void> openPricing(WidgetTester tester, {Size size = const Size(1400, 1000), bool arabic = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ShowcaseApp());
  await tester.pump(const Duration(seconds: 1));
  if (arabic) {
    await tester.tap(find.text('العربية'));
    await tester.pump(const Duration(seconds: 1));
  }
  await tester.scrollUntilVisible(whatsappCta, 300, scrollable: scrollable);
  await Scrollable.ensureVisible(tester.element(trialCta), alignment: 0.4);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  late List<String> opened;
  late _NoopClient client;
  setUp(() {
    opened = [];
    openExternalUrl = opened.add;
    earlyAccessClient = client = _NoopClient();
  });

  // ------------------------------------------------------------------ WhatsApp links (pure)

  test('WhatsApp link: number 201551111711 and the exact English / Arabic pre-filled messages', () {
    for (final (lang, msg) in [
      ('en', 'Hello Afreet Team, I would like to purchase an Afreet license. Please share the available plans and payment details.'),
      ('ar', 'مرحبًا فريق عفريت، أريد شراء ترخيص لتطبيق Afreet. برجاء إرسال تفاصيل الخطط وطرق الدفع.'),
    ]) {
      final uri = Uri.parse(whatsappUrl(lang));
      expect(uri.scheme, 'https');
      expect(uri.host, 'wa.me');
      expect(uri.path, '/201551111711');
      expect(uri.queryParameters['text'], msg, reason: lang);
      expect(whatsappUrl(lang), isNot(contains('+')), reason: 'spaces are %20, not +');
    }
  });

  // ------------------------------------------------------------------ English

  testWidgets('English: three EGP plans with the right billing, Yearly highlighted as best value', (tester) async {
    await openPricing(tester);
    for (final (plan, name, price, period) in [
      ('month', 'Monthly', '99', 'per month'),
      ('year', 'Yearly', '499', 'per year'),
      ('lifetime', 'Lifetime', '999', 'one-time payment'),
    ]) {
      expect(inPlan(plan, find.text(name)), findsOneWidget, reason: plan);
      expect(inPlan(plan, find.text(price)), findsOneWidget, reason: plan);
      expect(inPlan(plan, find.text('EGP')), findsOneWidget, reason: plan);
      expect(inPlan(plan, find.text(period)), findsOneWidget, reason: plan);
    }
    expect(inPlan('year', find.text('BEST VALUE')), findsOneWidget);
    expect(find.text('BEST VALUE'), findsOneWidget, reason: 'only the yearly plan is highlighted');
    expect(find.textContaining('\$'), findsNothing, reason: 'no dollar prices left');
    expect(find.textContaining('Save '), findsNothing, reason: 'no invented savings');
    expect(find.text('All prices are in Egyptian pounds (EGP).'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('English: primary CTA = free trial (goes to the existing trial form), secondary = WhatsApp', (tester) async {
    await openPricing(tester);
    expect(find.descendant(of: trialCta, matching: find.text('Try Afreet First — Free Trial')), findsOneWidget);
    expect(find.descendant(of: whatsappCta, matching: find.text('Buy a License via WhatsApp')), findsOneWidget);
    // the trial button is the filled (primary) one; WhatsApp is the outline (secondary) one
    expect(tester.getRect(trialCta).top, lessThan(tester.getRect(whatsappCta).top), reason: 'trial comes first');

    await tester.tap(whatsappCta);
    await tester.pump();
    expect(opened, [whatsappUrl('en')]);

    await tester.tap(trialCta);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100)); // let the 700 ms scroll animation run
    }
    final email = find.descendant(of: find.byKey(const ValueKey('ea-email')), matching: find.byType(TextField));
    expect(email, findsOneWidget);
    final r = tester.getRect(email);
    expect(r.top >= 0 && r.bottom <= 1000, isTrue, reason: 'scrolled to the existing early-access / free-trial form');
    expect(client.calls, 0, reason: 'nothing is submitted by just scrolling');
    expect(opened.length, 1, reason: 'the trial button opens no external link');
  });

  testWidgets('no online-payment UI or wording anywhere on the page', (tester) async {
    await openPricing(tester);
    for (final t in ['Pay ', 'checkout', 'Checkout', 'Encrypted', 'Complete your purchase']) {
      expect(find.textContaining(t), findsNothing, reason: t);
    }
  });

  // ------------------------------------------------------------------ Arabic

  testWidgets('Arabic: RTL, prices in جنيه, Arabic billing words, Arabic CTAs and WhatsApp message', (tester) async {
    await openPricing(tester, arabic: true);
    expect(Directionality.of(tester.element(trialCta)), TextDirection.rtl);
    for (final (plan, price, period) in [('month', '99', 'شهريًا'), ('year', '499', 'سنويًا'), ('lifetime', '999', 'مدى الحياة')]) {
      expect(inPlan(plan, find.text(price)), findsOneWidget, reason: plan);
      expect(inPlan(plan, find.text('جنيه')), findsOneWidget, reason: plan);
      expect(inPlan(plan, find.text(period)), findsOneWidget, reason: plan);
    }
    expect(inPlan('year', find.text('أفضل قيمة')), findsOneWidget);
    expect(find.descendant(of: trialCta, matching: find.text('جرّب عفريت مجانًا الأول')), findsOneWidget);
    expect(find.descendant(of: whatsappCta, matching: find.text('لشراء الترخيص تواصل معنا عبر واتساب')), findsOneWidget);
    await tester.tap(whatsappCta);
    await tester.pump();
    expect(opened, [whatsappUrl('ar')]);
    expect(tester.takeException(), isNull);
  });

  // ------------------------------------------------------------------ mobile

  testWidgets('mobile (360 px): stacked cards, full-width CTAs, no overflow', (tester) async {
    await openPricing(tester, size: const Size(360, 780));
    expect(tester.takeException(), isNull);
    final m = tester.getRect(find.byKey(const ValueKey('plan-month')));
    final y = tester.getRect(find.byKey(const ValueKey('plan-year')));
    expect(y.top, greaterThan(m.bottom), reason: 'cards stack vertically');
    expect(tester.getRect(trialCta).width, greaterThan(250), reason: 'primary CTA is wide on phones');
    await tester.tap(whatsappCta);
    await tester.pump();
    expect(opened, [whatsappUrl('en')]);
  });
}
