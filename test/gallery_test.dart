// Real-car gallery + phone tour: assets exist, captions exist in EN + AR, the viewer opens and pages.
import 'dart:io';

import 'package:afreetcarplayshowcase/site/i18n.dart';
import 'package:afreetcarplayshowcase/site/sections/gallery.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  test('every gallery image exists and has EN + AR captions', () {
    final ids = [for (final c in carShots) c.$2, for (final p in phoneShots) p.$2];
    for (final a in [for (final c in carShots) c.$1, for (final p in phoneShots) p.$1]) {
      expect(File(a).existsSync(), isTrue, reason: a);
    }
    for (final lang in ['en', 'ar']) {
      for (final id in ids) {
        expect(strings[lang]!['g_${id}_t'], isNotNull, reason: '$lang g_${id}_t');
        expect(strings[lang]!['g_${id}_d'], isNotNull, reason: '$lang g_${id}_d');
      }
    }
  });

  testWidgets('tapping a car photo opens the full-screen viewer, which pages and closes', (tester) async {
    await openSite(tester, arabic: true);
    await bringIntoView(tester, find.byKey(const ValueKey('car-dash')));
    await tester.tap(find.byKey(const ValueKey('car-dash')));
    await frames(tester, 6);
    expect(find.text(strings['ar']!['g_dash_t']!), findsNWidgets(2)); // card + viewer caption
    await tester.tap(find.byKey(const ValueKey('viewer-left')));
    await frames(tester, 6);
    expect(find.text('2 / ${allShots.length}'), findsOneWidget); // RTL: left arrow = next
    await tester.tap(find.byKey(const ValueKey('viewer-close')));
    await frames(tester, 6);
    expect(find.byKey(const ValueKey('viewer-close')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
