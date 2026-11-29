// HTTP client: request shape and mapping of every server answer. No network (MockClient).
import 'dart:convert';

import 'package:afreetcarplayshowcase/early_access/early_access_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final endpoint = Uri.parse('https://proj.supabase.co/functions/v1/request-early-access');

HttpEarlyAccessClient clientFor(int status, Object body, {List<http.Request>? sent, Future<String> Function(String, String)? captcha}) =>
    HttpEarlyAccessClient(
      endpoint: endpoint,
      siteKey: 'site-key',
      captcha: captcha ?? (key, lang) async => 'token-$key-$lang',
      client: MockClient((req) async {
        sent?.add(req);
        return http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
      }),
    );

void main() {
  test('sends the normalized email, locale and captcha token as JSON; no keys or credentials', () async {
    final sent = <http.Request>[];
    final r = await clientFor(200, {'ok': true, 'code': 'invited'}, sent: sent).submit(email: '  Me@Example.COM ', locale: 'ar');
    expect(r, EarlyAccessOutcome.invited);
    final req = sent.single;
    expect(req.method, 'POST');
    expect(req.url, endpoint);
    expect(req.headers['Content-Type'], startsWith('application/json'));
    expect(req.headers.keys.map((k) => k.toLowerCase()), isNot(contains('authorization')));
    expect(req.headers.keys.map((k) => k.toLowerCase()), isNot(contains('apikey')));
    expect(jsonDecode(req.body), {'email': 'me@example.com', 'locale': 'ar', 'captchaToken': 'token-site-key-ar'});
  });

  test('maps every server answer', () async {
    final cases = <(int, Map<String, Object>, EarlyAccessOutcome)>[
      (200, {'ok': true, 'code': 'invited'}, EarlyAccessOutcome.invited),
      (200, {'ok': true, 'code': 'already_registered'}, EarlyAccessOutcome.alreadyRegistered),
      (400, {'ok': false, 'code': 'invalid_email'}, EarlyAccessOutcome.invalidEmail),
      (400, {'ok': false, 'code': 'captcha_failed'}, EarlyAccessOutcome.captchaFailed),
      (429, {'ok': false, 'code': 'rate_limited'}, EarlyAccessOutcome.rateLimited),
      (503, {'ok': false, 'code': 'unavailable'}, EarlyAccessOutcome.unavailable),
      (502, {'ok': false, 'code': 'email_failed'}, EarlyAccessOutcome.error),
      (500, {'ok': false, 'code': 'server_error'}, EarlyAccessOutcome.error),
      (403, {'ok': false, 'code': 'forbidden'}, EarlyAccessOutcome.error),
      (200, {'unexpected': true}, EarlyAccessOutcome.error),
    ];
    for (final (status, body, want) in cases) {
      expect(await clientFor(status, body).submit(email: 'a@example.com', locale: 'en'), want, reason: '$status $body');
    }
  });

  test('not configured -> unavailable, without any request', () async {
    var called = false;
    final c = HttpEarlyAccessClient(endpoint: null, siteKey: '', client: MockClient((_) async { called = true; return http.Response('', 200); }));
    expect(await c.submit(email: 'a@example.com', locale: 'en'), EarlyAccessOutcome.unavailable);
    expect(called, isFalse);
  });

  test('invalid email is rejected before the captcha or network', () async {
    var captchaCalled = false;
    final c = clientFor(200, {'ok': true, 'code': 'invited'}, captcha: (_, _) async { captchaCalled = true; return 't'; });
    expect(await c.submit(email: 'nope', locale: 'en'), EarlyAccessOutcome.invalidEmail);
    expect(captchaCalled, isFalse);
  });

  test('captcha failure and network failure', () async {
    final noCaptcha = clientFor(200, {'ok': true, 'code': 'invited'}, captcha: (_, _) => Future.error(Exception('turnstile_error')));
    expect(await noCaptcha.submit(email: 'a@example.com', locale: 'en'), EarlyAccessOutcome.captchaFailed);
    final offline = HttpEarlyAccessClient(endpoint: endpoint, siteKey: 'k', captcha: (_, _) async => 't', client: MockClient((_) => throw http.ClientException('offline')));
    expect(await offline.submit(email: 'a@example.com', locale: 'en'), EarlyAccessOutcome.error);
  });

  test('email validation mirrors the server', () {
    for (final ok in ['a@b.co', 'John.Doe+cars@Gmail.com', ' x@y.org ']) {
      expect(isValidEmail(ok), isTrue, reason: ok);
    }
    for (final bad in ['', 'plain', 'a@b', 'a..b@c.com', '.a@b.com', 'a@-b.com', 'a b@c.com', 'a@b.c']) {
      expect(isValidEmail(bad), isFalse, reason: bad);
    }
  });
}
