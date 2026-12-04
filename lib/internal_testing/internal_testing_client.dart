// Talks to the `request-internal-testing` Supabase Edge Function (Internal Testing channel).
// Separate from the Early Access / Closed Testing client, which is unchanged; only the shared email
// validation and the Turnstile helper are reused.
//
// Build-time configuration (public value), e.g. in .env:
//   INTERNAL_TESTING_ENDPOINT = https://<project-ref>.supabase.co/functions/v1/request-internal-testing
// TURNSTILE_SITE_KEY is shared with the Early Access form.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../early_access/early_access_client.dart' show isValidEmail, normalizeEmail;
import '../early_access/turnstile.dart';

enum InternalTestingOutcome { queued, alreadyRegistered, full, invalidEmail, captchaFailed, rateLimited, unavailable, error }

class InternalTestingCapacity {
  final int capacity, available, expiryDays;
  const InternalTestingCapacity({required this.capacity, required this.available, required this.expiryDays});
}

abstract class InternalTestingClient {
  /// False when the site was built without INTERNAL_TESTING_ENDPOINT: the section is then hidden.
  bool get configured;
  Future<InternalTestingCapacity?> capacity();
  Future<InternalTestingOutcome> submit({required String email, required String locale});
}

class HttpInternalTestingClient implements InternalTestingClient {
  final Uri? endpoint;
  final String siteKey;
  final http.Client _http;
  final Future<String> Function(String siteKey, String lang) _captcha;

  HttpInternalTestingClient({required this.endpoint, required this.siteKey, http.Client? client, Future<String> Function(String, String)? captcha})
      : _http = client ?? http.Client(),
        _captcha = captcha ?? turnstileToken;

  factory HttpInternalTestingClient.fromEnvironment() {
    const url = String.fromEnvironment('INTERNAL_TESTING_ENDPOINT');
    const key = String.fromEnvironment('TURNSTILE_SITE_KEY');
    final uri = Uri.tryParse(url);
    final ok = uri != null && (uri.scheme == 'https' || uri.host == 'localhost' || uri.host == '127.0.0.1');
    return HttpInternalTestingClient(endpoint: url.isNotEmpty && ok ? uri : null, siteKey: key);
  }

  @override
  bool get configured => endpoint != null && siteKey.isNotEmpty;

  @override
  Future<InternalTestingCapacity?> capacity() async {
    final url = endpoint;
    if (url == null) return null;
    try {
      final res = await _http.get(url).timeout(const Duration(seconds: 15));
      final j = jsonDecode(res.body);
      if (res.statusCode != 200 || j is! Map || j['ok'] != true) return null;
      return InternalTestingCapacity(
        capacity: (j['capacity'] as num).toInt(),
        available: (j['available'] as num).toInt(),
        expiryDays: (j['expiry_days'] as num? ?? 30).toInt(),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<InternalTestingOutcome> submit({required String email, required String locale}) async {
    final url = endpoint;
    if (url == null || siteKey.isEmpty) return InternalTestingOutcome.unavailable;
    if (!isValidEmail(email)) return InternalTestingOutcome.invalidEmail;
    final String token;
    try {
      token = await _captcha(siteKey, locale);
    } catch (_) {
      return InternalTestingOutcome.captchaFailed;
    }
    try {
      final res = await _http
          .post(url, headers: const {'Content-Type': 'application/json'}, body: jsonEncode({'email': normalizeEmail(email), 'locale': locale, 'captchaToken': token}))
          .timeout(const Duration(seconds: 25));
      String? code;
      try {
        final j = jsonDecode(res.body);
        if (j is Map && j['code'] is String) code = j['code'] as String;
      } catch (_) {}
      return switch (code) {
        'queued' when res.statusCode == 200 => InternalTestingOutcome.queued,
        'already_registered' when res.statusCode == 200 => InternalTestingOutcome.alreadyRegistered,
        'full' => InternalTestingOutcome.full,
        'invalid_email' => InternalTestingOutcome.invalidEmail,
        'captcha_failed' => InternalTestingOutcome.captchaFailed,
        'rate_limited' => InternalTestingOutcome.rateLimited,
        'unavailable' => InternalTestingOutcome.unavailable,
        _ => InternalTestingOutcome.error,
      };
    } catch (_) {
      return InternalTestingOutcome.error;
    }
  }
}

/// The client the page uses. Tests replace it with a fake.
InternalTestingClient internalTestingClient = HttpInternalTestingClient.fromEnvironment();
