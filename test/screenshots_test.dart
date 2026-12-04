// Feature inventory + real screenshots: every feature has complete EN/AR copy, every screenshot
// is a real JPEG under assets/, and the explorer opens every feature.
import 'dart:io';
import 'dart:typed_data';

import 'package:afreetcarplayshowcase/site/analytics.dart';
import 'package:afreetcarplayshowcase/site/features.dart';
import 'package:afreetcarplayshowcase/site/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// (width, height) read from the JPEG header (SOF marker).
(int, int) jpegSize(Uint8List b) {
  var i = 2;
  while (i < b.length) {
    if (b[i] != 0xFF) {
      i++;
      continue;
    }
    final m = b[i + 1];
    final len = (b[i + 2] << 8) | b[i + 3];
    if (m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC) {
      return (((b[i + 7] << 8) | b[i + 8]), ((b[i + 5] << 8) | b[i + 6]));
    }
    i += 2 + len;
  }
  throw StateError('no SOF marker');
}

Future<void> openFeature(WidgetTester tester, String cat, String id, {bool arabic = false}) async {
  await openSite(tester, arabic: arabic);
  await bringIntoView(tester, find.byKey(ValueKey('cat-$cat')));
  await tester.tap(find.byKey(ValueKey('cat-$cat')));
  await frames(tester, 6);
  await tapCentered(tester, find.byKey(ValueKey('feat-$id')));
  await frames(tester, 6);
}

void main() {
  test('feature ids are unique and every category has features', () {
    expect(features.map((f) => f.id).toSet().length, features.length);
    for (final c in categories) {
      expect(featuresIn(c.id), isNotEmpty, reason: c.id);
    }
    expect(features.every((f) => categories.any((c) => c.id == f.cat)), isTrue);
  });

  test('every feature and category has name, headline, value and scenario in EN and AR', () {
    for (final lang in ['en', 'ar']) {
      for (final f in features) {
        for (final k in ['n', 'h', 'b', 's']) {
          expect(strings[lang]!['f_${f.id}_$k'], isNotNull, reason: '$lang f_${f.id}_$k');
        }
      }
      for (final c in categories) {
        expect(strings[lang]!['cat_${c.id}'], isNotNull, reason: '$lang cat_${c.id}');
      }
    }
  });

  test('Arabic covers every English key', () {
    final missing = strings['en']!.keys.where((k) => !strings['ar']!.containsKey(k)).toList();
    expect(missing, isEmpty);
  });

  test('only experimental work is marked in development', () {
    expect([for (final f in features) if (f.avail == Avail.inDevelopment) f.id], ['car_screen']);
  });

  test('every screenshot is a real JPEG declared under assets/screenshots/ with the expected shape', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('- assets/screenshots/'));
    for (final f in features.where((f) => f.shot != null)) {
      final file = File(f.shot!);
      expect(file.existsSync(), isTrue, reason: f.shot);
      final (w, h) = jpegSize(file.readAsBytesSync());
      if (f.phone) {
        // phone captures: tall 19.5:9 (PhoneFrame uses 1080x2340, BoxFit.cover)
        expect(h / w, closeTo(2340 / 1080, 0.03), reason: f.shot);
      } else {
        expect(w > 1000 && h > 1000, isTrue, reason: f.shot);
      }
    }
  });

  testWidgets('explorer: each category and feature can be opened, with view events', (tester) async {
    final events = <(String, Map<String, Object?>)>[];
    analyticsSink = (e, p) => events.add((e, p));
    await openSite(tester);
    await bringIntoView(tester, find.byKey(const ValueKey('cat-auto')));
    for (final c in categories) {
      await tapCentered(tester, find.byKey(ValueKey('cat-${c.id}')));
      await frames(tester, 6);
      for (final f in featuresIn(c.id)) {
        await tapCentered(tester, find.byKey(ValueKey('feat-${f.id}')));
        await frames(tester, 6);
        expect(find.byKey(ValueKey('spot-${f.id}')), findsOneWidget, reason: f.id);
        expect(find.text(strings['en']!['f_${f.id}_h']!), findsOneWidget, reason: f.id);
      }
    }
    final viewed = {for (final e in events) if (e.$1 == 'feature_view') e.$2['feature']};
    expect(viewed, containsAll(features.map((f) => f.id).where((id) => id != featuresIn(categories.first.id).first.id))); // the default one is shown without a click
    expect(tester.takeException(), isNull);
  });

  testWidgets('in-development feature shows its badge, not a premium upsell', (tester) async {
    await openFeature(tester, 'connect', 'car_screen');
    final spot = find.byKey(const ValueKey('spot-car_screen'));
    expect(find.descendant(of: spot, matching: find.text('In development')), findsOneWidget);
    expect(find.descendant(of: spot, matching: find.text('Unlock Premium')), findsNothing);
  });


  testWidgets('mobile (360 px): explorer works without overflow', (tester) async {
    await loadFonts();
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openSite(tester, size: const Size(360, 780));
    await bringIntoView(tester, find.byKey(const ValueKey('cat-safety')));
    await tester.tap(find.byKey(const ValueKey('cat-safety')));
    await frames(tester, 8);
    expect(find.byKey(const ValueKey('spot-sos')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
