// HttpInternalTestingClient: maps the sign-up reply (immediate vs scheduled processing) and the status check.
import 'dart:convert';

import 'package:afreetcarplayshowcase/internal_testing/internal_testing_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final endpoint = Uri.parse('https://proj.supabase.co/functions/v1/request-internal-testing');

HttpInternalTestingClient clientFor(http.Response Function(http.Request) answer, [List<http.Request>? seen]) => HttpInternalTestingClient(
      endpoint: endpoint,
      siteKey: 'site-key',
      captcha: (_, _) async => 'captcha-token',
      client: MockClient((r) async {
        seen?.add(r);
        return answer(r);
      }),
    );

http.Response j(Object body, [int status = 200]) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  test('queued + processing started -> queued, keeps the ticket', () async {
    final c = clientFor((_) => j({'ok': true, 'code': 'queued', 'processing': 'started', 'ticket': 'abc.def'}));
    expect(await c.submit(email: 'a@gmail.com', locale: 'en'), InternalTestingOutcome.queued);
    expect(c.lastTicket, 'abc.def');
  });

  test('queued + processing scheduled -> queuedScheduled', () async {
    final c = clientFor((_) => j({'ok': true, 'code': 'queued', 'processing': 'scheduled', 'ticket': 'abc.def'}));
    expect(await c.submit(email: 'a@gmail.com', locale: 'en'), InternalTestingOutcome.queuedScheduled);
    expect(c.lastTicket, 'abc.def');
  });

  test('a reply that is not an accepted sign-up leaves no ticket behind', () async {
    final c = clientFor((_) => j({'ok': true, 'code': 'queued', 'processing': 'started', 'ticket': 'abc.def'}));
    await c.submit(email: 'a@gmail.com', locale: 'en');
    final dup = clientFor((_) => j({'ok': true, 'code': 'already_registered', 'status': 'pending', 'ticket': 'x.y'}));
    expect(await dup.submit(email: 'a@gmail.com', locale: 'en'), InternalTestingOutcome.alreadyRegistered);
    expect(dup.lastTicket, isNull);
    final err = clientFor((_) => j({'ok': false, 'code': 'server_error'}, 500));
    expect(await err.submit(email: 'a@gmail.com', locale: 'en'), InternalTestingOutcome.error);
    expect(err.lastTicket, isNull);
  });

  test('capacity reads the rotating flag (absent = false)', () async {
    final on = await clientFor((_) => j({'ok': true, 'capacity': 100, 'available': 0, 'expiry_days': 30, 'rotating': true})).capacity();
    expect(on!.rotating, isTrue);
    expect(on.closed, isFalse);
    final off = await clientFor((_) => j({'ok': true, 'capacity': 100, 'available': 0, 'expiry_days': 30})).capacity();
    expect(off!.rotating, isFalse);
    expect(off.closed, isTrue);
  });

  test('invitationSent is true only for state invitation_sent', () async {
    final seen = <http.Request>[];
    var state = 'processing';
    final c = clientFor((_) => j({'ok': true, 'state': state}), seen);
    for (final (s, want) in [('processing', false), ('added', false), ('ended', false), ('invitation_sent', true)]) {
      state = s;
      expect(await c.invitationSent('abc.def'), want, reason: s);
    }
    expect(seen.last.method, 'GET');
    expect(seen.last.url.queryParameters['ticket'], 'abc.def');
    expect(seen.last.url.path, endpoint.path);
  });

  test('invitationSent is false on errors', () async {
    expect(await clientFor((_) => j({'ok': false, 'code': 'bad_ticket'}, 400)).invitationSent('x'), isFalse);
    expect(await clientFor((_) => http.Response('not json', 200)).invitationSent('x'), isFalse);
    expect(await clientFor((_) => throw http.ClientException('offline')).invitationSent('x'), isFalse);
  });
}
