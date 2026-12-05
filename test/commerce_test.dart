// Commercial sections: Android Auto, gallery filters, Support, new FAQ entries,
// navigation to every section, EN + AR copy and mobile layouts without overflow.

import 'package:afreetcarplayshowcase/internal_testing/internal_testing_client.dart';
import 'package:afreetcarplayshowcase/open_url.dart';

import 'package:afreetcarplayshowcase/site/i18n.dart';
import 'package:afreetcarplayshowcase/site/nav.dart';
import 'package:afreetcarplayshowcase/site/sections/closing.dart';
import 'package:afreetcarplayshowcase/site/sections/gallery.dart';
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

void main() {
  late List<String> opened;
  setUp(() {
    internalTestingClient = _ItClient();
    opened = [];
    openExternalUrl = opened.add;
  });

  test('new copy exists in EN and AR', () {
    final en = strings['en']!;
    final keys = [for (final k in en.keys) if (RegExp(r'^(aa_|gl_|sp_|nav_)').hasMatch(k)) k];
    expect(keys.length, greaterThan(40));
    for (final k in [...keys, 'hero_license', 'cta_choose_license', for (final i in FaqSection.order) ...['q$i', 'a$i']]) {
      expect(strings['ar']![k], isNotNull, reason: 'ar $k');
      expect(en[k], isNotNull, reason: 'en $k');
    }
  });

  test('every nav item points at a page section and has a label', () {
    for (final (_, key) in navItems) {
      expect(strings['en']![key], isNotNull, reason: key);
    }
  });

  testWidgets('nav links reach every section', (tester) async {
    await openSite(tester);
    for (final (id, key) in navItems) {
      await tester.tap(find.text(strings['en']![key]!).first);
      await frames(tester, 14);
      expect(tester.takeException(), isNull, reason: id);
    }
    // the last link (support) lands on the support section
    expect(find.byKey(const ValueKey('sp-wa')), findsOneWidget);
  });

  testWidgets('Android Auto section lists the car tiles', (tester) async {
    await openSite(tester);
    await bringIntoView(tester, find.byKey(const ValueKey('aa-get')));
    for (final id in ['youtube', 'kids', 'radio', 'speed', 'quiz', 'voice', 'sos']) {
      expect(find.byKey(ValueKey('aa-$id')), findsOneWidget, reason: id);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('gallery filters change the shots and the viewer pages within the filter', (tester) async {
    await openSite(tester);
    await bringIntoView(tester, find.byKey(const ValueKey('gal-cat-phone')));
    await tester.tap(find.byKey(const ValueKey('gal-cat-phone')));
    await frames(tester, 8);
    expect(find.byKey(const ValueKey('car-dash')), findsNothing);
    final first = find.byKey(ValueKey('phone-${phoneShots.first.$2}'));
    expect(first, findsOneWidget);
    await tester.tap(first);
    await frames(tester, 6);
    expect(find.text('1 / ${phoneShots.length}'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('viewer-right')));
    await frames(tester, 6);
    expect(find.text('2 / ${phoneShots.length}'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('viewer-close')));
    await frames(tester, 6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hero license CTA goes to pricing', (tester) async {
    await openSite(tester);
    await tester.tap(find.byKey(const ValueKey('hero-license')));
    await frames(tester, 14);
    expect(find.byKey(const ValueKey('plan-life')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final arabic in [false, true]) {
    testWidgets('mobile 360 px (${arabic ? 'AR' : 'EN'}): new sections lay out without overflow', (tester) async {
      await openSite(tester, size: const Size(360, 780), arabic: arabic);
      for (final k in ['aa-get', 'gal-cat-all', 'sp-fixes']) {
        await bringIntoView(tester, find.byKey(ValueKey(k)));
        expect(tester.takeException(), isNull, reason: k);
      }
    });
  }
}
