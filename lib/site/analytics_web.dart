import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Pushes `{event, ...props}` to window.dataLayer (if present) and dispatches `afreet:analytics`.
void send(String event, Map<String, Object?> props) {
  final payload = <String, Object?>{'event': event, ...props}.jsify() as JSObject;
  final dataLayer = globalContext['dataLayer'];
  if (dataLayer != null) (dataLayer as JSObject).callMethod('push'.toJS, payload);
  final init = JSObject()..['detail'] = payload;
  final ctor = globalContext['CustomEvent'] as JSFunction;
  final ev = ctor.callAsConstructor<JSObject>('afreet:analytics'.toJS, init);
  globalContext.callMethod('dispatchEvent'.toJS, ev);
}
