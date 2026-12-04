// Internal Testing section: separate from Early Access, capacity display, full state, outcomes, Arabic.
import 'dart:async';

import 'package:afreetcarplayshowcase/early_access/early_access_client.dart';
import 'package:afreetcarplayshowcase/internal_testing/internal_testing_client.dart';
import 'package:afreetcarplayshowcase/site/analytics.dart';
import 'package:afreetcarplayshowcase/site/sections/internal_testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

class FakeItClient implements InternalTestingClient {
  FakeItClient(this.outcome, {this.cap = const InternalTestingCapacity(capacity: 100, available: 37, expiryDays: 30)});
  InternalTestingOutcome outcome;
  InternalTestingCapacity? cap;
  Completer<void>? gate;
  final calls = <(String, String)>[];
  @override
  bool configured = true;

  @override
  Future<InternalTestingCapacity?> capacity() async => cap;

  /// Ticket the next accepted sign-up returns (null = server gave none).
  String? ticket = 'req-1.sig';
  /// Answers of the status check, in order (the last one repeats).
  List<bool> sentAnswers = [false];
  final statusCalls = <String>[];

  @override
  String? lastTicket;

  @override
  Future<InternalTestingOutcome> submit({required String email, required String locale}) async {
    calls.add((email, locale));
    lastTicket = null;
    if (gate != null) await gate!.future;
    if (outcome == InternalTestingOutcome.queued || outcome == InternalTestingOutcome.queuedScheduled) lastTicket = ticket;
    return outcome;
  }

  @override
  Future<bool> invitationSent(String ticket) async {
    statusCalls.add(ticket);
    return sentAnswers[(statusCalls.length - 1).clamp(0, sentAnswers.length - 1)];
  }
}

class NoEarlyAccess implements EarlyAccessClient {
  int calls = 0;
  @override
  Future<EarlyAccessOutcome> submit({required String email, required String locale}) async {
    calls++;
    return EarlyAccessOutcome.invited;
  }
}

final itField = find.byKey(const ValueKey('it-email'));
final itSubmit = find.byKey(const ValueKey('it-submit'));

Future<void> openIt(WidgetTester tester, {bool arabic = false, Size size = const Size(1400, 1000)}) async {
  await openSite(tester, arabic: arabic, size: size);
  await bringIntoView(tester, itSubmit);
}

void main() {
  late FakeItClient client;
  late NoEarlyAccess ea;
  late List<String> events;
  setUp(() {
    internalTestingClient = client = FakeItClient(InternalTestingOutcome.queued);
    earlyAccessClient = ea = NoEarlyAccess();
    events = [];
    analyticsSink = (e, p) => events.add(e);
  });

  testWidgets('same copy and layout as the (hidden) Early Access form', (tester) async {
    await openIt(tester);
    expect(find.text('Join Early Access.'), findsOneWidget, reason: 'shown once: the Closed Testing form is hidden');
    expect(find.text('What happens next'), findsOneWidget);
    expect(find.text('Your Google account email'), findsOneWidget);
    expect(find.descendant(of: itSubmit, matching: find.text('Get AFREET DRIVE')), findsOneWidget);
    expect(find.byKey(const ValueKey('ea-submit')), findsNothing);
    expect(find.text('37 of 100 spots left'), findsNothing, reason: 'no capacity counter, like Early Access');
    expect(tester.takeException(), isNull);
  });

  testWidgets('submit queues the request through the Internal Testing client only', (tester) async {
    await openIt(tester);
    client.gate = Completer<void>();
    await tester.enterText(itField, ' Buyer@Gmail.com ');
    await tester.tap(itSubmit);
    await tester.pump();
    expect(find.text('Sending your invitation...'), findsOneWidget);
    await tester.tap(itSubmit); // double submit ignored
    client.gate!.complete();
    await tester.pumpAndSettle();
    expect(client.calls, [(' Buyer@Gmail.com ', 'en')]);
    expect(ea.calls, 0, reason: 'the Early Access (Closed Testing) client is never used');
    expect(find.byKey(const ValueKey('it-result-queued')), findsOneWidget);
    expect(events, containsAllInOrder(['internal_testing_submit', 'internal_testing_result']));
  });

  testWidgets('invalid email is rejected locally', (tester) async {
    await openIt(tester);
    await tester.enterText(itField, 'nope');
    await tester.tap(itSubmit);
    await tester.pump();
    expect(client.calls, isEmpty);
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
  });

  testWidgets('duplicate and full outcomes are explained', (tester) async {
    await openIt(tester);
    client.outcome = InternalTestingOutcome.alreadyRegistered;
    await tester.enterText(itField, 'a@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('it-result-alreadyRegistered')), findsOneWidget);

    client.outcome = InternalTestingOutcome.full;
    client.cap = const InternalTestingCapacity(capacity: 100, available: 0, expiryDays: 30);
    await tester.enterText(itField, 'b@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('it-result-full')), findsOneWidget);
    expect(find.text('All spots are taken'), findsOneWidget); // disabled button
  });

  testWidgets('when full on load: field disabled and nothing can be sent', (tester) async {
    client.cap = const InternalTestingCapacity(capacity: 100, available: 0, expiryDays: 30);
    await openIt(tester);
    await tester.tap(itSubmit);
    await tester.pump();
    expect(client.calls, isEmpty);
    expect(tester.widget<TextField>(itField).enabled, isFalse);
  });

  testWidgets('Arabic copy and locale', (tester) async {
    await openIt(tester, arabic: true);
    expect(find.text('خش في الوصول المبكر.'), findsOneWidget);
    await tester.enterText(itField, 'arabi@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    expect(client.calls.single.$2, 'ar');
  });

  testWidgets('not configured: the section is not shown at all', (tester) async {
    client.configured = false;
    await openSite(tester);
    expect(itSubmit, findsNothing);
    expect(find.text('Join Early Access.'), findsNothing);
  });

  Future<void> nextPoll(WidgetTester tester) async {
    await tester.pump(InternalTestingSection.pollEvery);
    await tester.pump();
  }

  testWidgets('immediate processing: says processing started, never "sent" until the worker confirms', (tester) async {
    await openIt(tester);
    client.sentAnswers = [false, false, true];
    await tester.enterText(itField, 'now@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('it-result-queued')), findsOneWidget);
    expect(find.textContaining('started adding you'), findsOneWidget);
    expect(find.textContaining('has been sent'), findsNothing);
    await nextPoll(tester);
    await nextPoll(tester);
    expect(find.byKey(const ValueKey('it-result-queued')), findsOneWidget, reason: 'still not confirmed');
    await nextPoll(tester);
    expect(find.byKey(const ValueKey('it-result-invitationSent')), findsOneWidget);
    expect(find.textContaining('Your invitation email has been sent'), findsOneWidget);
    expect(client.statusCalls, ['req-1.sig', 'req-1.sig', 'req-1.sig']);
    await nextPoll(tester);
    expect(client.statusCalls.length, 3, reason: 'polling stops once sent');
    expect(events, contains('internal_testing_invitation_sent'));
  });

  testWidgets('immediate processing unavailable: explains the scheduled fallback', (tester) async {
    await openIt(tester);
    client.outcome = InternalTestingOutcome.queuedScheduled;
    await tester.enterText(itField, 'later@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('it-result-queuedScheduled')), findsOneWidget);
    expect(find.textContaining('within about 30 minutes'), findsOneWidget);
    client.sentAnswers = [true];
    await nextPoll(tester);
    expect(find.byKey(const ValueKey('it-result-invitationSent')), findsOneWidget, reason: 'the scheduled run is followed too');
  });

  testWidgets('polling gives up after maxPolls and never claims success', (tester) async {
    await openIt(tester);
    await tester.enterText(itField, 'slow@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    for (var i = 0; i < InternalTestingSection.maxPolls + 3; i++) {
      await nextPoll(tester);
    }
    expect(client.statusCalls.length, InternalTestingSection.maxPolls);
    expect(find.byKey(const ValueKey('it-result-queued')), findsOneWidget);
  });

  testWidgets('no polling for duplicates, rejections or a sign-up without a ticket', (tester) async {
    await openIt(tester);
    for (final o in [InternalTestingOutcome.alreadyRegistered, InternalTestingOutcome.rateLimited, InternalTestingOutcome.error]) {
      client.outcome = o;
      await tester.enterText(itField, 'x${o.index}@gmail.com');
      await tester.tap(itSubmit);
      await tester.pumpAndSettle();
      await nextPoll(tester);
    }
    client.outcome = InternalTestingOutcome.queued;
    client.ticket = null;
    await tester.enterText(itField, 'noticket@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    await nextPoll(tester);
    expect(client.statusCalls, isEmpty);
  });

  testWidgets('editing the email stops following the previous request', (tester) async {
    await openIt(tester);
    await tester.enterText(itField, 'first@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    await tester.enterText(itField, 'second@gmail.com');
    await tester.pump();
    client.sentAnswers = [true];
    await nextPoll(tester);
    expect(client.statusCalls, isEmpty);
    expect(find.byKey(const ValueKey('it-result-invitationSent')), findsNothing);
  });

  testWidgets('Arabic: the three messages', (tester) async {
    await openIt(tester, arabic: true);
    await tester.enterText(itField, 'arabi@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    expect(find.textContaining('بدأنا نضيفك'), findsOneWidget);
    client.sentAnswers = [true];
    await nextPoll(tester);
    expect(find.textContaining('إيميل الدعوة اتبعت'), findsOneWidget);
    client.outcome = InternalTestingOutcome.queuedScheduled;
    await tester.enterText(itField, 'arabi2@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    expect(find.textContaining('نص ساعة'), findsOneWidget);
  });

  testWidgets('rolling testers: full list keeps the form open and explains the rotation', (tester) async {
    client.cap = const InternalTestingCapacity(capacity: 100, available: 0, expiryDays: 30, rotating: true);
    await openIt(tester);
    expect(find.text('All spots are taken'), findsNothing);
    expect(tester.widget<TextField>(itField).enabled, isTrue);
    await tester.enterText(itField, 'late@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    expect(client.calls.single.$1, 'late@gmail.com');
    expect(find.byKey(const ValueKey('it-result-queued')), findsOneWidget);
    expect(find.textContaining('has been sent'), findsNothing, reason: 'never before the worker confirms');
  });

  testWidgets('rolling testers in Arabic', (tester) async {
    client.cap = const InternalTestingCapacity(capacity: 100, available: 0, expiryDays: 30, rotating: true);
    await openIt(tester, arabic: true);
    expect(tester.widget<TextField>(itField).enabled, isTrue);
    expect(find.text('الأماكن خلصت'), findsNothing);
  });

  testWidgets('mobile layout has no overflow', (tester) async {
    await openIt(tester, size: const Size(360, 800));
    expect(tester.takeException(), isNull);
    expect(itSubmit, findsOneWidget);
  });
}
