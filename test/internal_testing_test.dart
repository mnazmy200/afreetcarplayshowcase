// Internal Testing section: separate from Early Access, capacity display, full state, outcomes, Arabic.
import 'dart:async';

import 'package:afreetcarplayshowcase/early_access/early_access_client.dart';
import 'package:afreetcarplayshowcase/internal_testing/internal_testing_client.dart';
import 'package:afreetcarplayshowcase/site/analytics.dart';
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

  @override
  Future<InternalTestingOutcome> submit({required String email, required String locale}) async {
    calls.add((email, locale));
    if (gate != null) await gate!.future;
    return outcome;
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

  testWidgets('shows title, opt-in note and available spots', (tester) async {
    await openIt(tester);
    expect(find.text('Get the newest build first.'), findsOneWidget);
    expect(find.text('37 of 100 spots left'), findsOneWidget);
    expect(find.textContaining('Accept invite'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('submit queues the request through the Internal Testing client only', (tester) async {
    await openIt(tester);
    client.gate = Completer<void>();
    await tester.enterText(itField, ' Buyer@Gmail.com ');
    await tester.tap(itSubmit);
    await tester.pump();
    expect(find.text('Adding you to the queue...'), findsOneWidget);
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
    expect(find.text('All spots are taken'), findsNWidgets(2)); // capacity line + disabled button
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
    expect(find.text('فاضل 37 مكان من 100'), findsOneWidget);
    await tester.enterText(itField, 'arabi@gmail.com');
    await tester.tap(itSubmit);
    await tester.pumpAndSettle();
    expect(client.calls.single.$2, 'ar');
  });

  testWidgets('not configured: the section is not shown at all', (tester) async {
    client.configured = false;
    await openSite(tester);
    expect(itSubmit, findsNothing);
    expect(find.text('Get the newest build first.'), findsNothing);
  });

  testWidgets('mobile layout has no overflow', (tester) async {
    await openIt(tester, size: const Size(360, 800));
    expect(tester.takeException(), isNull);
    expect(itSubmit, findsOneWidget);
  });
}
