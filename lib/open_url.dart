// Opens an external link in a new tab (web). Tests replace [openExternalUrl] to capture the URL.
import 'open_url_stub.dart' if (dart.library.js_interop) 'open_url_web.dart' as impl;

void Function(String url) openExternalUrl = impl.openUrl;
