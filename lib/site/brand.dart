// AFREET DRIVE - visual identity and business configuration (edit prices / links here only).
import 'package:flutter/material.dart';

class Brand {
  Brand._();

  // deep automotive green-black (brand dark background #14201A)
  static const bg0 = Color(0xFF0E1712);
  static const bg1 = Color(0xFF14201A);
  static const bg2 = Color(0xFF1A2921);
  static const surface = Color(0x0DFFFFFF);
  static const surfaceHi = Color(0x17FFFFFF);
  static const stroke = Color(0x1AFFFFFF);
  static const strokeHi = Color(0x33FFFFFF);

  // brand greens: primary #12A150, dark #0B5D30 (the "neon" names are kept from the first design)
  static const neon = Color(0xFF12A150);
  static const neonSoft = Color(0xFF7BE3A6);
  static const neonDeep = Color(0xFF0B5D30);

  // brand yellow: primary calls to action and the Lifetime plan
  static const gold = Color(0xFFFFC928);
  static const goldSoft = Color(0xFFFFE07A);
  static const onGold = Color(0xFF1F1600);

  static const text = Color(0xFFF3F6F4);
  static const text2 = Color(0xFFA7B1AC);
  static const text3 = Color(0xFF6A7570);

  // functional colours (safety only)
  static const amber = Color(0xFFFFB547);
  static const red = Color(0xFFFF5A5F);

  static const neonGradient = LinearGradient(colors: [neonSoft, neon, neonDeep], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const goldGradient = LinearGradient(colors: [goldSoft, gold, Color(0xFFE9A800)], begin: Alignment.topLeft, end: Alignment.bottomRight);

  static String font(String lang) => lang == 'ar' ? 'Cairo' : 'Inter';
}

/// Breakpoints (mobile first).
class Bp {
  Bp._();
  static bool phone(BuildContext c) => MediaQuery.sizeOf(c).width < 640;
  static bool tablet(BuildContext c) => MediaQuery.sizeOf(c).width < 1024;
  static bool desktop(BuildContext c) => MediaQuery.sizeOf(c).width >= 1024;
}

/// Whether motion should be reduced (OS "reduce motion" / "disable animations").
bool reduceMotion(BuildContext c) => MediaQuery.maybeDisableAnimationsOf(c) ?? false;

// ============================================================================ offer (edit these)

/// Prices (Egyptian pounds) used everywhere on the page. Change them here only.
/// Licenses are bought via WhatsApp; the website takes no online payments.
/// (In-app Google Play purchases exist in the app but are switched off.)
class Offer {
  Offer._();
  static const monthly = 99;
  static const yearly = 499;
  static const lifetime = 999;
  static const trialHours = 24; // the app's free trial

  /// Original prices, shown struck through next to the discounted prices above.
  static const wasMonthly = 199;
  static const wasYearly = 999;
  static const wasLifetime = 1999;

  /// The limited-time discount ends here (Cairo time, UTC+2). After it, the struck-through prices,
  /// badges and countdown disappear on their own and only the plain prices remain.
  static final saleEnds = DateTime.utc(2026, 12, 31, 21, 59, 59); // 31 Dec 2026, 23:59:59 Cairo

  /// Clock used for the sale; tests replace it.
  static DateTime Function() clock = DateTime.now;
  static bool get saleOn => clock().isBefore(saleEnds);
  static Duration get saleLeft => saleOn ? saleEnds.difference(clock()) : Duration.zero;

  /// Percent off, rounded: 1999 -> 999 is 50.
  static int off(int was, int now) => ((was - now) * 100 / was).round();

  /// "999 EGP" / "999 جنيه"
  static String money(int v, String lang) => lang == 'ar' ? '$v جنيه' : '$v EGP';

  /// A price per day rounded UP to the next half pound, so "under X a day" stays true: 499/yr -> "1.5 EGP".
  static String perDay(int yearly, String lang) {
    final v = (yearly / 365 * 2).ceil() / 2;
    final n = v == v.roundToDouble() ? '${v.toInt()}' : '$v';
    return lang == 'ar' ? '$n جنيه' : '$n EGP';
  }
}

enum Plan { month, year, lifetime }

extension PlanX on Plan {
  int get price => switch (this) { Plan.month => Offer.monthly, Plan.year => Offer.yearly, Plan.lifetime => Offer.lifetime };
  int get was => switch (this) { Plan.month => Offer.wasMonthly, Plan.year => Offer.wasYearly, Plan.lifetime => Offer.wasLifetime };
  int get off => Offer.off(was, price);
  String get id => switch (this) { Plan.month => 'month', Plan.year => 'year', Plan.lifetime => 'life' };
}

/// Real links used by the page.
class Links {
  Links._();

  /// Google Play closed-testing opt-in page (works for testers enrolled through Early Access).
  static const playTesting = 'https://play.google.com/apps/testing/com.aacarplayaa.app';
}
