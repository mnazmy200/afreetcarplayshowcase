// YouTube section: right after the hero, real car photo, six points, CTA to the sign-up form, Arabic, mobile.
import 'package:afreetcarplayshowcase/internal_testing/internal_testing_client.dart';
import 'package:afreetcarplayshowcase/site/analytics.dart';
import 'package:afreetcarplayshowcase/site/features.dart';
import 'package:afreetcarplayshowcase/site/i18n.dart';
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
  late List<(String, Map<String, Object?>)> events;
  setUp(() {
    internalTestingClient = _ItClient();
    events = [];
    analyticsSink = (e, p) => events.add((e, p));
  });

  testWidgets('hero leads with YouTube on the car screen', (tester) async {
    await openSite(tester);
    expect(find.text('YouTube on your\ncar screen.'), findsOneWidget);
    expect(find.text('YouTube on any car with Android Auto'), findsOneWidget);
  });

  testWidgets('YouTube section: photo, six points, CTA scrolls to the sign-up form', (tester) async {
    await openSite(tester);
    await bringIntoView(tester, find.byKey(const ValueKey('yt-cta')));
    expect(find.text('Your car screen.\nNow it plays YouTube.'), findsOneWidget);
    expect(find.byKey(const ValueKey('yt-shot')), findsOneWidget);
    for (final k in ['yt_1', 'yt_2', 'yt_3', 'yt_4', 'yt_5', 'yt_6']) {
      expect(find.byKey(ValueKey('yt-point-$k')), findsOneWidget, reason: k);
    }
    await tester.tap(find.byKey(const ValueKey('yt-cta')));
    await frames(tester, 40);
    expect(events.any((e) => e.$1 == 'hero_cta_click' && e.$2['location'] == 'youtube'), isTrue);
    expect(tester.getRect(find.byKey(const ValueKey('it-submit'))).top, inInclusiveRange(0, 1000));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arabic and mobile: no overflow', (tester) async {
    await openSite(tester, size: const Size(390, 844), arabic: true);
    await bringIntoView(tester, find.byKey(const ValueKey('yt-cta')));
    expect(find.text('شاشة عربيتك.\nبقت بتشغّل يوتيوب.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('copy never says video works or is blocked while driving', () {
    final re = RegExp(r'while driving|parked only|audio only|أثناء السواقة|وإنت سايق|وانت سايق', caseSensitive: false);
    for (final lang in ['en', 'ar']) {
      strings[lang]!.forEach((k, v) {
        if (k.startsWith('yt_') || k.startsWith('hero_') || k.startsWith('f_youtube')) expect(re.hasMatch(v), isFalse, reason: '$lang $k');
      });
    }
  });

  test('the catalog opens on YouTube and every new feature has copy in both languages', () {
    expect(categories.first.id, 'media');
    expect(featuresIn('media').first.id, 'youtube');
    for (final id in ['home_designs', 'car_wallpaper', 'panorama', 'trip_wallet', 'data_usage', 'help']) {
      for (final lang in ['en', 'ar']) {
        for (final p in ['n', 'h', 'b', 's']) {
          expect(strings[lang]!['f_${id}_$p'], isNotNull, reason: '$lang f_${id}_$p');
        }
      }
    }
  });
}
