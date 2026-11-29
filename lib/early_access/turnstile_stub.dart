Future<String> turnstileToken(String siteKey, String lang) =>
    Future.error(UnsupportedError('Turnstile is only available on the web build'));
