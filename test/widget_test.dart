// Early Access section: states, validation, double-submit protection, Arabic RTL, desktop + mobile.
import 'dart:async';

import 'package:afreetcarplayshowcase/early_access/early_access_client.dart';
import 'package:afreetcarplayshowcase/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

/// Scrolls the form to the middle of the screen (clear of the fixed nav bar and sticky buy bar).
Future<void> centerForm(WidgetTester tester) async {
  await tester.scrollUntilVisible(submitButton, 250, scrollable: find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first);
  await Scrollable.ensureVisible(tester.element(submitButton), alignment: 0.5);
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> openPage(WidgetTester tester, {Size size = const Size(1400, 1000)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ShowcaseApp());
  await tester.pump(const Duration(seconds: 1));
  await centerForm(tester);
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> submit(WidgetTester tester, String email) async {
  await tester.enterText(emailField, email);
  await tester.tap(submitButton);
  await tester.pump();
}

void main() {
  late FakeClient client;
  setUp(() => earlyAccessClient = client = FakeClient(EarlyAccessOutcome.invited));

  testWidgets('desktop: title, subtitle, labelled input and button are shown', (tester) async {
    await openPage(tester);
    expect(find.text('Get Early Access to Afreetplay'), findsOneWidget);
    expect(find.text('Be among the first to experience Afreetplay.'), findsOneWidget);
    expect(find.text('Enter your email address'), findsOneWidget);
    expect(find.descendant(of: submitButton, matching: find.text('Get Early Access')), findsOneWidget);
    // open testing: no Google Group step on the page
    expect(find.text('You get an email confirming your 1-day free trial (24 hours)'), findsOneWidget);
    expect(find.text('Download Afreet from Google Play with the same Google account you registered with'), findsOneWidget);
    expect(find.textContaining('Become a tester'), findsNothing);
    expect(find.textContaining('Group'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid email: inline error, nothing is sent', (tester) async {
    await openPage(tester);
    await submit(tester, 'not-an-email');
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
    expect(client.calls, isEmpty);
    // typing again clears the error
    await tester.enterText(emailField, 'still typing');
    await tester.pump();
    expect(find.text('Please enter a valid email address.'), findsNothing);
  });

  testWidgets('loading state, double-submit protection, then success', (tester) async {
    await openPage(tester);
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("You're on the list! Check your inbox for your invitation."), findsOneWidget);
    expect(find.text('Sending your invitation...'), findsNothing);
  });

  testWidgets('duplicate state', (tester) async {
    client.outcome = EarlyAccessOutcome.alreadyRegistered;
    await openPage(tester);
    await submit(tester, 'again@example.com');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("You're already registered. Check your inbox for your invitation."), findsOneWidget);
  });

  for (final o in [EarlyAccessOutcome.error, EarlyAccessOutcome.unavailable]) {
    testWidgets('error state (${o.name})', (tester) async {
      client.outcome = o;
      await openPage(tester);
      await submit(tester, 'someone@example.com');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    });
  }

  testWidgets('rate-limited and captcha states have their own messages', (tester) async {
    client.outcome = EarlyAccessOutcome.rateLimited;
    await openPage(tester);
    await submit(tester, 'someone@example.com');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Too many attempts. Please wait a few minutes and try again.'), findsOneWidget);

    client.outcome = EarlyAccessOutcome.captchaFailed;
    await tester.tap(submitButton);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("We couldn't complete the security check. Please try again."), findsOneWidget);
  });

  testWidgets('result is announced to screen readers (live region)', (tester) async {
    final handle = tester.ensureSemantics();
    await openPage(tester);
    await submit(tester, 'a11y@example.com');
    await tester.pump(const Duration(milliseconds: 400));
    final node = tester.getSemantics(find.byKey(const ValueKey('ea-result')));
    expect(node.flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });

  testWidgets('Arabic: right-to-left layout, Arabic copy, locale sent as "ar"', (tester) async {
    await openPage(tester);
    await tester.tap(find.text('العربية'));
    await tester.pump(const Duration(seconds: 1));
    await centerForm(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('احصل على الوصول المبكر إلى عفريت بلاي'), findsOneWidget);
    expect(Directionality.of(tester.element(submitButton)), TextDirection.rtl);
    // the email itself stays left-to-right
    expect(tester.widget<TextField>(emailField).textDirection, TextDirection.ltr);

    await submit(tester, 'arabic@example.com');
    await tester.pump(const Duration(milliseconds: 400));
    expect(client.calls.single.$2, 'ar');
    expect(find.text('أنت على القائمة! تفقّد بريدك الوارد لتجد دعوتك.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile (360 px): stacked layout without overflow, full flow works', (tester) async {
    await openPage(tester, size: const Size(360, 780));
    expect(tester.takeException(), isNull);
    final field = tester.getRect(emailField);
    final title = tester.getRect(find.text('Get Early Access to Afreetplay'));
    expect(field.top, greaterThan(title.bottom), reason: 'form is below the copy on phones');
    await submit(tester, 'phone@example.com');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("You're on the list! Check your inbox for your invitation."), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
