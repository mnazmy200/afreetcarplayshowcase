import 'dart:js_interop';

/// Defined in web/index.html. Resolves with a Turnstile token; shows a challenge only if Cloudflare asks for one.
@JS('afreetTurnstile')
external JSPromise<JSString> _afreetTurnstile(JSString siteKey, JSString lang);

Future<String> turnstileToken(String siteKey, String lang) async =>
    (await _afreetTurnstile(siteKey.toJS, lang.toJS).toDart).toDart;
