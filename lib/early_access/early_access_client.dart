// Talks to the `request-early-access` Supabase Edge Function.
//
// Build-time configuration (public values, not secrets), e.g. from .env:
//   flutter build web --dart-define-from-file=.env
//     EARLY_ACCESS_ENDPOINT = https://<project-ref>.supabase.co/functions/v1/request-early-access
//     TURNSTILE_SITE_KEY    = <Cloudflare Turnstile site key>
// No Supabase key of any kind is shipped to the browser.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'turnstile.dart';

enum EarlyAccessOutcome { invited, alreadyRegistered, invalidEmail, captchaFailed, rateLimited, unavailable, error }

abstract class EarlyAccessClient {
  Future<EarlyAccessOutcome> submit({required String email, required String locale});
}

/// Same rules as the server (which re-validates everything).
final _emailRe = RegExp(
  r"^[a-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[a-z0-9!#$%&'*+/=?^_`{|}~-]+)*@[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)*\.(?:[a-z]{2,63}|xn--[a-z0-9-]{1,59})$",
);

String normalizeEmail(String raw) => raw.trim().toLowerCase();

bool isValidEmail(String raw) {
  final e = normalizeEmail(raw);
  return e.length >= 6 && e.length <= 254 && e.indexOf('@') <= 64 && _emailRe.hasMatch(e);
}

class HttpEarlyAccessClient implements EarlyAccessClient {
  final Uri? endpoint;
  final String siteKey;
  final http.Client _http;
  final Future<String> Function(String siteKey, String lang) _captcha;

  HttpEarlyAccessClient({required this.endpoint, required this.siteKey, http.Client? client, Future<String> Function(String, String)? captcha})
      : _http = client ?? http.Client(),
        _captcha = captcha ?? turnstileToken;

  factory HttpEarlyAccessClient.fromEnvironment() {
    const url = String.fromEnvironment('EARLY_ACCESS_ENDPOINT');
    const key = String.fromEnvironment('TURNSTILE_SITE_KEY');
    final uri = Uri.tryParse(url);
    final ok = uri != null && (uri.scheme == 'https' || uri.host == 'localhost' || uri.host == '127.0.0.1');
    return HttpEarlyAccessClient(endpoint: url.isNotEmpty && ok ? uri : null, siteKey: key);
  }

  @override
  Future<EarlyAccessOutcome> submit({required String email, required String locale}) async {
    final url = endpoint;
    if (url == null || siteKey.isEmpty) return EarlyAccessOutcome.unavailable;
    if (!isValidEmail(email)) return EarlyAccessOutcome.invalidEmail;

    final String token;
    try {
      token = await _captcha(siteKey, locale);
    } catch (_) {
      return EarlyAccessOutcome.captchaFailed;
    }

    try {
      final res = await _http
          .post(url,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({'email': normalizeEmail(email), 'locale': locale, 'captchaToken': token}))
          .timeout(const Duration(seconds: 25));
      final code = _code(res.body);
      if (res.statusCode == 200 && code == 'invited') return EarlyAccessOutcome.invited;
      if (res.statusCode == 200 && code == 'already_registered') return EarlyAccessOutcome.alreadyRegistered;
      return switch (code) {
        'invalid_email' => EarlyAccessOutcome.invalidEmail,
        'captcha_failed' => EarlyAccessOutcome.captchaFailed,
        'rate_limited' => EarlyAccessOutcome.rateLimited,
        'unavailable' => EarlyAccessOutcome.unavailable,
        _ => EarlyAccessOutcome.error,
      };
    } catch (_) {
      return EarlyAccessOutcome.error;
    }
  }

  static String? _code(String body) {
    try {
      final j = jsonDecode(body);
      return j is Map && j['code'] is String ? j['code'] as String : null;
    } catch (_) {
      return null;
    }
  }
}

/// The client the page uses. Tests replace it with a fake.
EarlyAccessClient earlyAccessClient = HttpEarlyAccessClient.fromEnvironment();
