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

/// queued           saved, and the worker was started right away
/// queuedScheduled  saved; the immediate start was unavailable, so the 30-minute schedule picks it up
/// invitationSent   the worker verified the address on the Play list AND sent the invitation email
///                  (only ever reported from the status check, never from the sign-up itself)
enum InternalTestingOutcome { queued, queuedScheduled, invitationSent, alreadyRegistered, full, invalidEmail, captchaFailed, rateLimited, unavailable, error }

class InternalTestingCapacity {
  final int capacity, available, expiryDays;
  /// Rolling testers: when the list is full, new sign-ups replace the oldest testers instead of being refused.
  final bool rotating;
  const InternalTestingCapacity({required this.capacity, required this.available, required this.expiryDays, this.rotating = false});

  /// No free spot AND no rotation: only then is the form closed.
  bool get closed => available <= 0 && !rotating;
}

abstract class InternalTestingClient {
  /// False when the site was built without INTERNAL_TESTING_ENDPOINT: the section is then hidden.
  bool get configured;
  Future<InternalTestingCapacity?> capacity();
  Future<InternalTestingOutcome> submit({required String email, required String locale});

  /// Status ticket of the last successful sign-up (null if none): lets this page follow that request.
  String? get lastTicket;

  /// True only once the worker has verified the address on the Play list and sent the invitation email.
  Future<bool> invitationSent(String ticket);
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
  String? lastTicket;

  @override
  Future<bool> invitationSent(String ticket) async {
    final url = endpoint;
    if (url == null) return false;
    try {
      final res = await _http.get(url.replace(queryParameters: {...url.queryParameters, 'ticket': ticket})).timeout(const Duration(seconds: 15));
      final j = jsonDecode(res.body);
      return res.statusCode == 200 && j is Map && j['ok'] == true && j['state'] == 'invitation_sent';
    } catch (_) {
      return false;
    }
  }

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
        rotating: j['rotating'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<InternalTestingOutcome> submit({required String email, required String locale}) async {
    final url = endpoint;
    lastTicket = null;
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
      String? code, processing;
      try {
        final j = jsonDecode(res.body);
        if (j is Map && j['code'] is String) code = j['code'] as String;
        if (j is Map && j['processing'] is String) processing = j['processing'] as String;
        if (j is Map && j['ticket'] is String && code == 'queued' && res.statusCode == 200) lastTicket = j['ticket'] as String;
      } catch (_) {}
      return switch (code) {
        'queued' when res.statusCode == 200 && processing == 'scheduled' => InternalTestingOutcome.queuedScheduled,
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
