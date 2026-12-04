// Conversion-funnel analytics hooks.
//
// The site has no analytics vendor. Every event is pushed to `window.dataLayer` (when a tag manager
// created it) and dispatched as a DOM `afreet:analytics` CustomEvent, so any tool can be attached
// in web/index.html without touching Dart. Nothing is sent anywhere by default.
//
// Events: hero_cta_click, explore_features_click, feature_category_select, feature_view,
// demo_screen_view, premium_cta_click, purchase_initiated, early_access_submit,
// early_access_result (outcome=invited is the conversion), play_testing_click, faq_open, lang_switch.
import 'analytics_stub.dart' if (dart.library.js_interop) 'analytics_web.dart' as impl;

/// Replaceable sink (tests capture events here).
void Function(String event, Map<String, Object?> props) analyticsSink = impl.send;

void track(String event, [Map<String, Object?> props = const {}]) {
  try {
    analyticsSink(event, props);
  } catch (_) {
    // analytics must never break the page
  }
}
