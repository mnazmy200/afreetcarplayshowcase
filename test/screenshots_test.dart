// "Inside Afreet" section: real screenshot files, exact aspect ratios, EN/AR captions, RTL, lazy list, mobile.
import 'dart:io';
import 'dart:typed_data';

import 'package:afreetcarplayshowcase/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// file -> (width, height) read from the JPEG header (SOF marker), so the test uses the real pixels.
(int, int) jpegSize(Uint8List b) {
  var i = 2;
  while (i < b.length) {
    if (b[i] != 0xFF) { i++; continue; }
    final m = b[i + 1];
    final len = (b[i + 2] << 8) | b[i + 3];
    if (m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC) {
      return (((b[i + 7] << 8) | b[i + 8]), ((b[i + 5] << 8) | b[i + 6]));
    }
    i += 2 + len;
  }
  throw StateError('no SOF marker');
}

const shots = {
  'dashboard': 'assets/screenshots/dashboard-wide.jpeg',
  'home': 'assets/screenshots/home-tall.jpeg',
  'flip': 'assets/screenshots/clock-flip.jpeg',
  'hourscale': 'assets/screenshots/clock-hour-scale.jpeg',
  'analog': 'assets/screenshots/clock-analog.jpeg',
  'ring': 'assets/screenshots/clock-energy-ring.jpeg',
};

const enTitles = {
  'dashboard': 'Your car dashboard',
  'home': 'Afreet home on a tall screen',
  'flip': 'Flip clock',
  'hourscale': 'Hour-scale clock',
  'analog': 'Classic analog clock',
  'ring': 'Neon ring clock',
};

final list = find.byKey(const ValueKey('inside-afreet-list'));
final pageScroll = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;

Future<void> openSection(WidgetTester tester, {Size size = const Size(1400, 1000), bool arabic = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ShowcaseApp());
  await tester.pump(const Duration(seconds: 1));
  if (arabic) {
    await tester.tap(find.text('العربية'));
    await tester.pump(const Duration(seconds: 1));
  }
  await tester.scrollUntilVisible(list, 300, scrollable: pageScroll);
  await Scrollable.ensureVisible(tester.element(list), alignment: 0.3);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  test('all 6 screenshot files exist, are JPEGs, and are declared under assets/screenshots/', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- assets/screenshots/'));
    for (final f in shots.values) {
      final file = File(f);
      expect(file.existsSync(), isTrue, reason: f);
      final b = file.readAsBytesSync();
      expect(b[0] == 0xFF && b[1] == 0xD8, isTrue, reason: '$f is a JPEG');
      expect(RegExp(r'^[a-z0-9-]+\.jpeg$').hasMatch(f.split('/').last), isTrue, reason: 'web-safe file name: $f');
    }
  });

  testWidgets('desktop: every card keeps its image\'s exact aspect ratio; captions shown', (tester) async {
    await openSection(tester);
    expect(find.text('Explore Afreet'), findsOneWidget);
    for (final (key, file) in shots.entries.map((e) => (e.key, e.value))) {
      // bring the card into view inside the horizontal list (it is built lazily)
      await tester.scrollUntilVisible(find.byKey(ValueKey('shot-$key')), 300, scrollable: find.descendant(of: list, matching: find.byType(Scrollable)));
      await tester.pump();
      final (w, h) = jpegSize(File(file).readAsBytesSync());
      final box = tester.getSize(find.byKey(ValueKey('shot-image-$key')));
      expect((box.width / box.height - w / h).abs(), lessThan(0.001), reason: '$key: ${box.width}x${box.height} vs ${w}x$h');
      final img = tester.widget<Image>(find.byKey(ValueKey('shot-image-$key')));
      expect(img.fit, BoxFit.contain);
      expect(img.image, isA<ResizeImage>(), reason: 'decoded at display size');
      expect(find.text(enTitles[key]!), findsOneWidget, reason: 'caption shown under $key');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arabic: RTL list and Arabic captions', (tester) async {
    await openSection(tester, arabic: true);
    expect(find.text('استكشف عفريت'), findsOneWidget);
    expect(Directionality.of(tester.element(list)), TextDirection.rtl);
    expect(find.text('لوحة سيارتك'), findsOneWidget);
    // RTL: the first card starts at the right side of the list
    final listRect = tester.getRect(list);
    final first = tester.getRect(find.byKey(const ValueKey('shot-dashboard')));
    expect(first.right, greaterThan(listRect.center.dx), reason: 'first card is on the right in Arabic');
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile (360 px): wide images shrink to fit, no overflow, list is lazy', (tester) async {
    await openSection(tester, size: const Size(360, 780));
    expect(tester.takeException(), isNull);
    final dash = tester.getSize(find.byKey(const ValueKey('shot-image-dashboard')));
    expect(dash.width, lessThanOrEqualTo(360 * 0.85 + 0.5), reason: 'never wider than ~85% of the screen');
    expect((dash.width / dash.height - 1448 / 1086).abs(), lessThan(0.001), reason: 'exact ratio, border takes no space');
    final built = shots.keys.where((k) => find.byKey(ValueKey('shot-$k'), skipOffstage: false).evaluate().isNotEmpty).length;
    expect(built, lessThan(shots.length), reason: 'only nearby screenshots are built (lazy)');
  });
}
