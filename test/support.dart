// Shared test helpers: real fonts (so layout matches the browser), page pumping and scrolling.
import 'dart:io';

import 'package:afreetcarplayshowcase/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

bool _fontsLoaded = false;

Future<void> loadFonts() async {
  if (_fontsLoaded) return;
  Future<void> family(String name, List<String> files) async {
    final l = FontLoader(name);
    for (final f in files) {
      l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await l.load();
  }

  await family('Inter', ['assets/fonts/Inter-Regular.ttf', 'assets/fonts/Inter-SemiBold.ttf', 'assets/fonts/Inter-ExtraBold.ttf']);
  await family('Cairo', ['assets/fonts/Cairo-Regular.ttf', 'assets/fonts/Cairo-Bold.ttf', 'assets/fonts/Cairo-ExtraBold.ttf']);
  _fontsLoaded = true;
}

/// The page's main vertical scrollable.
final pageScrollable = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;

Future<void> openSite(WidgetTester tester, {Size size = const Size(1400, 1000), bool arabic = false}) async {
  await loadFonts();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ShowcaseApp());
  await tester.pump(const Duration(seconds: 1));
  if (arabic) {
    await tester.tap(find.byKey(const ValueKey('lang-toggle')));
    await tester.pump(const Duration(seconds: 1));
  }
}

/// Lets several animation frames run (the page has looping animations, so never pumpAndSettle).
Future<void> frames(WidgetTester tester, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Scrolls [f] into the middle of the screen, clear of the nav bar and the sticky buy bar.
Future<void> bringIntoView(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 500, scrollable: pageScrollable);
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
  await frames(tester, 10);
}

/// Centres [f] (in every enclosing scrollable) so it is clear of the fixed nav bar, then taps it.
Future<void> tapCentered(WidgetTester tester, Finder f) async {
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
  await frames(tester, 3);
  await tester.tap(f);
}
