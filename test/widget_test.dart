// "Get AFREET DRIVE" (Early Access) section: states, validation, double-submit protection,
// funnel analytics, Arabic RTL, desktop + mobile.
import 'dart:async';

import 'package:afreetcarplayshowcase/early_access/early_access_client.dart';
import 'package:afreetcarplayshowcase/open_url.dart';
import 'package:afreetcarplayshowcase/site/analytics.dart';
import 'package:afreetcarplayshowcase/site/brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afreetcarplayshowcase/main.dart' show showClosedTesting;

import 'support.dart';

class FakeClient implements EarlyAccessClient {
  FakeClient(this.outcome);
  EarlyAccessOutcome outcome;
  Completer<void>? gate;
  final calls = <(String, String)>[];

  @override
  Future<EarlyAccessOutcome> submit({required String email, required String locale}) async {
    calls.add((email, locale));
    if (gate != null) await gate!.future;
    return outcome;
  }
}

final emailField = find.descendant(of: find.byKey(const ValueKey('ea-email')), matching: find.byType(TextField));
final submitButton = find.byKey(const ValueKey('ea-submit'));

Future<void> openForm(WidgetTester tester, {Size size = const Size(1400, 1000), bool arabic = false}) async {
  await openSite(tester, size: size, arabic: arabic);
  await bringIntoView(tester, submitButton);
}

Future<void> submit(WidgetTester tester, String email) async {
  await tester.enterText(emailField, email);
  await tester.tap(submitButton);
  await tester.pump();
}

void main() {
  late FakeClient client;
  late List<(String, Map<String, Object?>)> events;
  late List<String> opened;
  setUp(() {
    showClosedTesting = true; // the form is hidden on the live page; its behaviour is still tested
    earlyAccessClient = client = FakeClient(EarlyAccessOutcome.invited);
    events = [];
    analyticsSink = (e, p) => events.add((e, p));
    opened = [];
    openExternalUrl = opened.add;
  });

  testWidgets('desktop: title, steps, labelled input and button are shown', (tester) async {
    await openForm(tester);
    expect(find.text('Join Early Access.'), findsOneWidget);
    expect(find.text('Your Google account email'), findsOneWidget);
    expect(find.descendant(of: submitButton, matching: find.text('Get AFREET DRIVE')), findsOneWidget);
    expect(find.text('Install from Google Play with the same Google account.'), findsOneWidget);
    expect(find.textContaining('Group'), findsNothing, reason: 'no Google Group step on the page');
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid email: inline error, nothing is sent', (tester) async {
    await openForm(tester);
    await submit(tester, 'not-an-email');
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
    expect(client.calls, isEmpty);
    await tester.enterText(emailField, 'still typing');
    await tester.pump();
    expect(find.text('Please enter a valid email address.'), findsNothing);
  });

  testWidgets('loading, double-submit protection, success + conversion event', (tester) async {
    await openForm(tester);
    client.gate = Completer<void>();
    await submit(tester, '  Driver@Example.com ');
    expect(find.text('Sending your invitation...'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.tap(submitButton);
    await tester.tap(submitButton);
    await tester.pump();
    expect(client.calls.length, 1, reason: 'only one request while busy');
    expect(client.calls.single.$2, 'en');

    client.gate!.complete();
    await frames(tester, 5);
    expect(find.text("You're in! Check your inbox for your invitation."), findsOneWidget);
    expect(find.text('Sending your invitation...'), findsNothing);
    expect(events.map((e) => e.$1), containsAllInOrder(['early_access_submit', 'early_access_result']));
    expect(events.lastWhere((e) => e.$1 == 'early_access_result').$2['outcome'], 'invited');
  });

  testWidgets('duplicate state', (tester) async {
    client.outcome = EarlyAccessOutcome.alreadyRegistered;
    await openForm(tester);
    await submit(tester, 'again@example.com');
    await frames(tester, 4);
    expect(find.text("You're already registered. Check your inbox for your invitation."), findsOneWidget);
  });

  for (final (o, text) in [
    (EarlyAccessOutcome.error, 'Something went wrong. Please try again.'),
    (EarlyAccessOutcome.rateLimited, 'Too many attempts. Please wait a few minutes and try again.'),
    (EarlyAccessOutcome.captchaFailed, "We couldn't complete the security check. Please try again."),
    (EarlyAccessOutcome.unavailable, "Early Access sign-up is temporarily unavailable. Message us on WhatsApp and we'll get you in."),
  ]) {
    testWidgets('failure state: ${o.name}', (tester) async {
      client.outcome = o;
      await openForm(tester);
      await submit(tester, 'x@example.com');
      await frames(tester, 4);
      expect(find.text(text), findsOneWidget);
    });
  }

  testWidgets('result is announced to screen readers (live region)', (tester) async {
    final handle = tester.ensureSemantics();
    await openForm(tester);
    await submit(tester, 'x@example.com');
    await frames(tester, 4);
    final node = tester.getSemantics(find.byKey(const ValueKey('ea-result-invited')));
    expect(node.flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });

  testWidgets('"Already invited?" opens the Google Play testing page', (tester) async {
    await openForm(tester);
    await tester.tap(find.byKey(const ValueKey('ea-play')));
    expect(opened, [Links.playTesting]);
    expect(events.any((e) => e.$1 == 'play_testing_click'), isTrue);
  });

  testWidgets('Arabic: RTL, Arabic copy, locale sent as "ar"', (tester) async {
    await openForm(tester, arabic: true);
    expect(Directionality.of(tester.element(submitButton)), TextDirection.rtl);
    expect(find.text('خش في الوصول المبكر.'), findsOneWidget);
    await submit(tester, 'x@example.com');
    await frames(tester, 4);
    expect(client.calls.single.$2, 'ar');
    expect(find.text('تمام! شوف الإيميل عشان الدعوة.'), findsOneWidget);
  });

  testWidgets('mobile (360 px): stacked layout without overflow, full flow works', (tester) async {
    await openForm(tester, size: const Size(360, 780));
    await submit(tester, 'x@example.com');
    await frames(tester, 4);
    expect(find.text("You're in! Check your inbox for your invitation."), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
