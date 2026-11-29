// =============================================================================================
//  AFREET - product showcase page (Flutter Web, single file, English + Arabic)
// ---------------------------------------------------------------------------------------------
//  Stand-alone: not part of the app. Packages: http (early access form). Assets: none.
//  Early access: lib/early_access/ + web/index.html (Turnstile). Configure with --dart-define-from-file=.env
//
//    flutter create afreet_site && cd afreet_site
//    copy this file over lib/main.dart
//    flutter run -d chrome            (or: flutter build web --release)
//
//  The logo / app icon is drawn in code (same design as the launcher icon). Language toggle in
//  the top bar switches every text and the whole layout direction (RTL for Arabic).
// =============================================================================================

import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';

import 'early_access/early_access_client.dart';
import 'open_url.dart';
import 'whatsapp.dart';

void main() => runApp(const ShowcaseApp());

// ============================================================================ brand

class Brand {
  Brand._();
  static const night0 = Color(0xFF07060F);
  static const night1 = Color(0xFF0E0B24);
  static const night2 = Color(0xFF17113A);
  static const violet = Color(0xFF7A45FF);
  static const violetSoft = Color(0xFFB9A2FF);
  static const gold = Color(0xFFFFC94D);
  static const goldLight = Color(0xFFFFF1C4);
  static const ember = Color(0xFFE8892A);
  static const text = Color(0xFFF5F3FF);
  static const text2 = Color(0xFFB9B4D6);
  static const text3 = Color(0xFF7D78A0);
  static const card = Color(0x14FFFFFF);
  static const stroke = Color(0x22FFFFFF);
  static const green = Color(0xFF52E5A0);

  static const goldGradient = LinearGradient(colors: [goldLight, gold, ember], begin: Alignment.topLeft, end: Alignment.bottomRight);
}

// ============================================================================ offer (edit these)

/// Prices (Egyptian pounds) and policy numbers used everywhere on the page. Change them here only.
/// Licenses are bought via WhatsApp; the website takes no online payments.
class Offer {
  Offer._();
  static const monthly = 99;
  static const yearly = 499;
  static const lifetime = 999;
  static const trialDays = 1; // the app's free trial is 24 hours

  /// "999 EGP" / "999 جنيه"
  static String money(int v, String lang) => lang == 'ar' ? '$v جنيه' : '$v EGP';
}

enum Plan { month, year, lifetime }

extension _PlanX on Plan {
  int get price => switch (this) { Plan.month => Offer.monthly, Plan.year => Offer.yearly, Plan.lifetime => Offer.lifetime };
  String get nameKey => switch (this) { Plan.month => 'plan_month', Plan.year => 'plan_year', Plan.lifetime => 'plan_life' };
  String get periodKey => switch (this) { Plan.month => 'per_month', Plan.year => 'per_year', Plan.lifetime => 'per_life' };
}

// ============================================================================ texts (EN / AR)

const Map<String, Map<String, String>> _t = {
  'en': {
    'brand': 'Afreet',
    'tag': 'Your Smart Car Companion',
    'nav_features': 'Features',
    'nav_car': 'In the car',
    'nav_parking': 'Parking',
    'nav_privacy': 'Privacy',
    'nav_faq': 'FAQ',
    'get': 'Get Afreet',
    'lang': 'العربية',
    'hero_badge': 'For Android phones · Works with Android Auto',
    'hero_title': 'Your car, smarter.\nYour phone, at its best.',
    'hero_sub':
    'Afreet turns your phone into a beautiful car companion: a premium launcher on your Android Auto screen, live radio from around the world, a pro speedometer, smart parking, vehicle maintenance and your own media library - all in English and Arabic.',
    'cta_primary': 'Get Early Access',
    'cta_secondary': 'Explore features',
    // ---- early access
    'ea_kicker': 'EARLY ACCESS',
    'ea_title': 'Get Early Access to Afreetplay',
    'ea_sub': 'Be among the first to experience Afreetplay.',
    'ea_label': 'Enter your email address',
    'ea_hint': 'Use the email of the Google account you use on Google Play.',
    'ea_btn': 'Get Early Access',
    'ea_loading': 'Sending your invitation...',
    'ea_success': "You're on the list! Check your inbox for your invitation.",
    'ea_duplicate': "You're already registered. Check your inbox for your invitation.",
    'ea_error': 'Something went wrong. Please try again.',
    'ea_invalid': 'Please enter a valid email address.',
    'ea_captcha': "We couldn't complete the security check. Please try again.",
    'ea_rate': 'Too many attempts. Please wait a few minutes and try again.',
    'ea_spam': "Can't find it? Check your spam or promotions folder.",
    'ea_privacy': 'We use your email only to send your Afreetplay early access invitation.',
    'ea_steps': 'What happens next',
    'ea_s1': 'You get an email confirming your 1-day free trial (24 hours)',
    'ea_s2': 'Download Afreet from Google Play with the same Google account you registered with',
    'stat_1': 'Radio stations worldwide',
    'stat_2': 'Car clock designs',
    'stat_3': 'Accent palettes',
    'stat_4': 'Languages, full RTL',
    'feat_kicker': 'EVERYTHING IN ONE APP',
    'inside_kicker': 'INSIDE AFREET',
    'inside_title': 'Explore Afreet',
    'inside_sub': 'See Afreet on wide and tall car displays. Swipe to see more.',
    'shot_dashboard_t': 'Your car dashboard',
    'shot_dashboard_d': 'YouTube search, continue watching, media shortcuts, weather, speed and vehicle maintenance on one screen.',
    'shot_home_t': 'Afreet home on a tall screen',
    'shot_home_d': 'Clock with the Arabic date, Cairo weather, radio, YouTube search and quick media cards.',
    'shot_flip_t': 'Flip clock',
    'shot_flip_d': 'A large flip-style clock with the date.',
    'shot_hourscale_t': 'Hour-scale clock',
    'shot_hourscale_d': 'Glowing digital time with an hour bar and the date.',
    'shot_analog_t': 'Classic analog clock',
    'shot_analog_d': 'A bold analog clock face with the day of the month.',
    'shot_ring_t': 'Neon ring clock',
    'shot_ring_d': 'Neon rings around the time, with the date and a day-progress percentage.',
    'shot_1_t': 'Mobile Dashboard',
    'shot_1_d': 'Full control of your car and media from your phone.',
    'shot_2_t': 'Radio & Media',
    'shot_2_d': 'Thousands of stations and your own library.',
    'shot_3_t': 'Smart Parking',
    'shot_3_d': 'Save your location and find your car easily.',
    'shot_4_t': 'Maintenance Log',
    'shot_4_d': 'Track fuel, oil changes, and service history.',
    'shot_5_t': 'Speed Pro Mobile',
    'shot_5_d': 'Precise GPS speed and trip analytics.',
    'shot_6_t': 'Custom Clocks',
    'shot_6_d': 'Stunning designs for your phone and car.',
    'shot_7_t': 'Weather Forecast',
    'shot_7_d': 'Accurate road weather for your trips.',
    'shot_8_t': 'IPTV & Video',
    'shot_8_d': 'Watch your favorite content safely.',
    'shot_9_t': 'File Manager',
    'shot_9_d': 'Quick access to your offline media.',
    'shot_10_t': 'Settings & Themes',
    'shot_10_d': 'Personalize Afreet to match your car.',
    'feat_title': 'Built for the road, designed for you',
    'f_auto_t': 'Android Auto launcher',
    'f_auto_d': 'A premium, glanceable home on your car screen: clock, weather, radio, speed and your favourite tools one tap away.',
    'f_radio_t': 'World radio',
    'f_radio_d': 'Browse stations by country and genre, search, keep recents - and control playback from the steering wheel or Bluetooth.',
    'f_speed_t': 'Speed Pro',
    'f_speed_d': 'Beautiful GPS gauges with max, average, trip distance and heading, speed-limit alerts and trip summaries.',
    'f_park_t': 'Smart Parking',
    'f_park_d': 'Save where you parked with floor, zone, notes, photos and voice notes - get reminders and walk back to your car.',
    'f_maint_t': 'Vehicle maintenance',
    'f_maint_d': 'Track services, see what is due or overdue, and get notified before it is time.',
    'f_weather_t': 'Weather that follows you',
    'f_weather_d': 'Pick any city or let the weather follow your current location - on the phone and in the car.',
    'f_videos_t': 'My Videos',
    'f_videos_d': 'Build a library from your phone videos: playlists, drag-to-reorder, search, resume and a smooth native player.',
    'f_yt_t': 'YouTube, Kids & Music',
    'f_yt_d': 'Watch and listen with a family-friendly YouTube Kids space and YouTube Music, plus a built-in browser.',
    'f_iptv_t': 'IPTV & playlists',
    'f_iptv_d': 'Add Xtream accounts or M3U playlists, browse live channels and movies, continue where you stopped.',
    'f_clock_t': 'Clock gallery',
    'f_clock_d': 'Dozens of stunning clock faces for the car display - from neon city to golden elegance.',
    'f_theme_t': 'Themes your way',
    'f_theme_d': 'Light, dark or system, curated accent palettes and car themes that match your mood.',
    'f_voice_t': 'Voice assistant',
    'f_voice_d': 'Search YouTube, start navigation in Google Maps or Waze, or search the web - just speak.',
    'car_kicker': 'ON YOUR CAR SCREEN',
    'car_title': 'A dashboard that feels made for your car',
    'car_sub':
    'Afreet uses the official Android Auto templates and its own premium launcher: large, clear tiles and controls that are easy to reach and quick to read.',
    'car_b1': 'Live radio with station art and steering-wheel controls',
    'car_b2': 'Speed gauges, weather, parking and maintenance at a glance',
    'car_b3': 'Clock gallery, photos and themes to personalise the cabin',
    'car_b4': 'Starts in the car, continues on the phone - always in sync',
    'car_np': 'NOW PLAYING',
    'car_station': 'Nile FM',
    'car_live': 'LIVE',
    'car_t_radio': 'Radio',
    'car_t_speed': 'Speed',
    'car_t_weather': 'Weather',
    'car_t_park': 'Find my car',
    'car_t_maint': 'Maintenance',
    'car_t_clock': 'Clock',
    'car_t_gallery': 'Gallery',
    'car_t_theme': 'Theme',
    'park_kicker': 'SMART PARKING',
    'park_title': 'Never lose your car again',
    'park_sub': 'One tap saves the spot. Afreet can even save it automatically when Android Auto disconnects.',
    'park_b1': 'Floor, zone and spot number',
    'park_b2': 'Take a photo with the camera or pick from the gallery',
    'park_b3': 'Voice notes and written notes',
    'park_b4': 'Paid-parking timer, cost estimate and reminders',
    'park_b5': 'Walking directions back to your car, share your location',
    'park_card_title': 'Parked · Level B3',
    'park_card_sub': 'Zone C · 1 h 12 min',
    'park_card_btn': 'Walk to car',
    'speed_kicker': 'SPEED PRO',
    'speed_title': 'Gauges worth looking at',
    'speed_sub': 'Pick from many designs and accent colours. Your choice appears on the car display too.',
    'speed_b1': 'Max, average, trip and heading',
    'speed_b2': 'Speed-limit alerts with sound',
    'speed_b3': 'Automatic trips and summaries',
    'kmh': 'km/h',
    'theme_kicker': 'PERSONALISE',
    'theme_title': 'Make it unmistakably yours',
    'theme_sub': 'Seven accent palettes, light and dark modes, eight car themes and a gallery of clock faces.',
    'how_kicker': 'HOW IT WORKS',
    'how_title': 'Up and running in a minute',
    'how_1_t': 'Install Afreet',
    'how_1_d': 'Get the app on your Android phone and start your free trial.',
    'how_2_t': 'Connect to your car',
    'how_2_d': 'Plug in or connect wirelessly - Afreet appears in Android Auto.',
    'how_3_t': 'Drive smarter',
    'how_3_d': 'Radio, speed, weather and parking - ready every time you drive.',
    'priv_kicker': 'PRIVACY & SAFETY',
    'priv_title': 'Honest by design',
    'priv_1_t': 'Your videos stay on your phone',
    'priv_1_d': 'My Videos reads files where they are. Nothing is uploaded - copies are made only if you ask.',
    'priv_2_t': 'Minimal data',
    'priv_2_d': 'Weather search sends only the city name you type. Your location is used only when you choose it.',
    'priv_3_t': 'Made for the road',
    'priv_3_d': 'Video plays on your phone. In the car, Afreet focuses on glanceable, driver-friendly screens.',
    'faq_kicker': 'FAQ',
    'faq_title': 'Questions, answered',
    'q1': 'Does Afreet work with Android Auto?',
    'a1': 'Yes. Afreet is an Android Auto app with its own premium launcher, radio, speed, weather, parking, maintenance, clocks and more.',
    'q3': 'Is Arabic fully supported?',
    'a3': 'Yes - every screen is available in Arabic and English, with a complete right-to-left layout.',
    'q4': 'Is there a free trial?',
    'a4': 'Yes. Start a free trial from the app, then activate a license to keep using Afreet.',
    'q5': 'Can the weather use my location?',
    'a5': 'Yes. Pick any city, or choose "Use my current location" and the weather follows you - on the phone and in the car.',
    'final_title': 'Ready for a smarter drive?',
    'final_sub': 'Install Afreet, connect your car and feel the difference on your very first trip.',
    'footer': 'Afreet · Your Smart Car Companion',
    'footer_note': 'Android and Android Auto are trademarks of Google LLC.',
    // ---- licensing / conversion
    'nav_pricing': 'Pricing',
    'cta_buy': 'Get lifetime access',
    'hero_price': 'Lifetime license {price} · pay once, no subscription',
    'trust_1': 'Free 1-day trial (24 hours)',
    'price_kicker': 'SIMPLE, HONEST PRICING',
    'price_title': 'Pick your pass. Keep every feature.',
    'price_sub': 'Every plan unlocks the full app - Android Auto launcher, radio, Speed Pro, parking, media and more. Try it free first, then pick the plan that suits you.',
    'plan_month': 'Monthly',
    'plan_year': 'Yearly',
    'plan_life': 'Lifetime',
    'per_month': 'per month',
    'per_year': 'per year',
    'per_life': 'one-time payment',
    'pf_all': 'Every feature unlocked',
    'pf_auto': 'Android Auto launcher & car screens',
    'pf_media': 'Radio, YouTube, IPTV & My Videos',
    'cmp_kicker': 'TRIAL VS LICENSE',
    'cmp_title': 'Loved the trial? Keep the magic.',
    'cmp_feature': 'What you get',
    'cmp_trial': 'Free trial',
    'cmp_pro': 'Licensed',
    'cmp_r1': 'All features & car screens',
    'cmp_r2': 'Access',
    'cmp_r2_trial': '24 hours',
    'cmp_r2_pro': 'Up to lifetime',
    'cmp_r3': 'Free updates',
    'cmp_r5': 'Keeps working after the trial',
    'conf_kicker': 'WHY BUY WITH CONFIDENCE',
    'conf_title': 'Built to be worth every cent',
    'c1_t': 'Try before you buy',
    'c1_d': 'Start a {days}-day free trial - no card required.',
    'c2_t': 'No subscription traps',
    'c2_d': 'Lifetime means lifetime. One payment, no renewals.',
    'c3_t': 'Free updates',
    'c3_d': 'New clocks, themes and features arrive at no extra cost.',
    'c6_t': 'Made with care',
    'c6_d': 'Fully bilingual, privacy-first and designed for drivers.',
    'q6': 'Which plan should I choose?',
    'a6': 'Start with the free 24-hour trial. Then choose Monthly, Yearly or Lifetime (the best value), and message us on WhatsApp to buy your license.',
    'q8': 'Can I use one license on several phones?',
    'a8': 'Each license activates one phone.',
    'bar_title': 'Try Afreet first',
    'bar_sub': 'Free 24-hour trial · plans from {monthly} per month',
    'bar_btn': 'Free Trial',
    'currency': 'EGP',
    'badge_best_value': 'BEST VALUE',
    'price_currency_note': 'All prices are in Egyptian pounds (EGP).',
    'trial_cta': 'Try Afreet First — Free Trial',
    'trial_cta_note': 'Try Afreet free for 24 hours before you buy. No purchase needed to try.',
    'wa_cta': 'Buy a License via WhatsApp',
    'wa_note': 'Ready to buy? Message us on WhatsApp for the plans and payment details.',
  },
  'ar': {
    'brand': 'عفريت',
    'tag': 'رفيقك الذكي في السيارة',
    'nav_features': 'المزايا',
    'nav_car': 'في السيارة',
    'nav_parking': 'الركن',
    'nav_privacy': 'الخصوصية',
    'nav_faq': 'الأسئلة',
    'get': 'احصل على عفريت',
    'lang': 'English',
    'hero_badge': 'لهواتف أندرويد · يعمل مع أندرويد أوتو',
    'hero_title': 'سيارتك أذكى.\nوهاتفك في أفضل حالاته.',
    'hero_sub':
    'يحوّل عفريت هاتفك إلى رفيق أنيق لسيارتك: واجهة فاخرة على شاشة أندرويد أوتو، وراديو مباشر من حول العالم، وعدّاد سرعة احترافي، وركن ذكي، وصيانة للسيارة، ومكتبة وسائطك الخاصة - وكل ذلك بالعربية والإنجليزية.',
    'cta_primary': 'احصل على الوصول المبكر',
    // ---- الوصول المبكر
    'ea_kicker': 'الوصول المبكر',
    'ea_title': 'احصل على الوصول المبكر إلى عفريت بلاي',
    'ea_sub': 'كن من أوائل من يجرّبون عفريت بلاي.',
    'ea_label': 'أدخل بريدك الإلكتروني',
    'ea_hint': 'استخدم بريد حساب Google الذي تستخدمه على Google Play.',
    'ea_btn': 'احصل على الوصول المبكر',
    'ea_loading': 'جارٍ إرسال دعوتك...',
    'ea_success': 'أنت على القائمة! تفقّد بريدك الوارد لتجد دعوتك.',
    'ea_duplicate': 'أنت مسجَّل بالفعل. تفقّد بريدك الوارد لتجد دعوتك.',
    'ea_error': 'حدث خطأ ما. يرجى المحاولة مرة أخرى.',
    'ea_invalid': 'يرجى إدخال بريد إلكتروني صحيح.',
    'ea_captcha': 'تعذّر إكمال التحقق الأمني. يرجى المحاولة مرة أخرى.',
    'ea_rate': 'محاولات كثيرة. يرجى الانتظار بضع دقائق ثم المحاولة مرة أخرى.',
    'ea_spam': 'لم تجدها؟ تفقّد مجلد الرسائل غير المرغوب فيها أو العروض.',
    'ea_privacy': 'نستخدم بريدك فقط لإرسال دعوة الوصول المبكر إلى عفريت بلاي.',
    'ea_steps': 'ماذا يحدث بعد ذلك',
    'ea_s1': 'تصلك رسالة تؤكد تفعيل تجربتك المجانية لمدة يوم واحد (24 ساعة)',
    'ea_s2': 'حمّل عفريت من Google Play بنفس حساب Google الذي سجلت به',
    'cta_secondary': 'استكشف المزايا',
    'stat_1': 'محطة راديو حول العالم',
    'stat_2': 'تصميم ساعة للسيارة',
    'stat_3': 'لوحات ألوان',
    'stat_4': 'لغتان مع دعم كامل للعربية',
    'feat_kicker': 'كل شيء في تطبيق واحد',
    'inside_kicker': 'داخل عفريت',
    'inside_title': 'استكشف عفريت',
    'inside_sub': 'شاهد عفريت على شاشات السيارات العريضة والطولية. اسحب لرؤية المزيد.',
    'shot_dashboard_t': 'لوحة سيارتك',
    'shot_dashboard_d': 'بحث يوتيوب، ومتابعة المشاهدة، واختصارات الوسائط، والطقس، والسرعة، وصيانة السيارة في شاشة واحدة.',
    'shot_home_t': 'شاشة عفريت الرئيسية على شاشة طولية',
    'shot_home_d': 'ساعة بالتاريخ العربي، وطقس القاهرة، والراديو، وبحث يوتيوب، وبطاقات وسائط سريعة.',
    'shot_flip_t': 'ساعة قلّابة',
    'shot_flip_d': 'ساعة كبيرة بأرقام قلّابة مع التاريخ.',
    'shot_hourscale_t': 'ساعة شريط الساعات',
    'shot_hourscale_d': 'وقت رقمي مضيء مع شريط للساعات والتاريخ.',
    'shot_analog_t': 'ساعة عقارب كلاسيكية',
    'shot_analog_d': 'واجهة ساعة عقارب بارزة مع يوم الشهر.',
    'shot_ring_t': 'ساعة الحلقات المضيئة',
    'shot_ring_d': 'حلقات نيون حول الوقت مع التاريخ ونسبة تقدّم اليوم.',
    'shot_1_t': 'لوحة تحكم الهاتف',
    'shot_1_d': 'تحكم كامل في سيارتك ووسائطك من هاتفك.',
    'shot_2_t': 'الراديو والوسائط',
    'shot_2_d': 'آلاف المحطات ومكتبتك الخاصة.',
    'shot_3_t': 'الركن الذكي',
    'shot_3_d': 'احفظ موقعك واعثر على سيارتك بسهولة.',
    'shot_4_t': 'سجل الصيانة',
    'shot_4_d': 'تتبع الوقود وتغيير الزيت وتاريخ الخدمة.',
    'shot_5_t': 'عداد السرعة المحمول',
    'shot_5_d': 'سرعة GPS دقيقة وتحليلات الرحلة.',
    'shot_6_t': 'ساعات مخصصة',
    'shot_6_d': 'تصميمات رائعة لهاتفك وسيارتك.',
    'shot_7_t': 'توقعات الطقس',
    'shot_7_d': 'طقس الطريق دقيق لرحلاتك.',
    'shot_8_t': 'IPTV والفيديو',
    'shot_8_d': 'شاهد محتواك المفضل بأمان.',
    'shot_9_t': 'مدير الملفات',
    'shot_9_d': 'وصول سريع لوسائطك بدون إنترنت.',
    'shot_10_t': 'الإعدادات والسمات',
    'shot_10_d': 'خصص عفريت ليتناسب مع سيارتك.',
    'feat_title': 'صُمّم للطريق، ومن أجلك',
    'f_auto_t': 'واجهة أندرويد أوتو',
    'f_auto_d': 'شاشة رئيسية فاخرة وسهلة القراءة على شاشة سيارتك: الساعة والطقس والراديو والسرعة وأدواتك المفضلة بلمسة واحدة.',
    'f_radio_t': 'راديو العالم',
    'f_radio_d': 'تصفّح المحطات حسب الدولة والنوع، وابحث، واحتفظ بالمحطات الأخيرة - وتحكّم بالتشغيل من المقود أو البلوتوث.',
    'f_speed_t': 'السرعة برو',
    'f_speed_d': 'عدّادات GPS أنيقة مع السرعة القصوى والمتوسطة ومسافة الرحلة والاتجاه، وتنبيهات حدّ السرعة وملخصات الرحلات.',
    'f_park_t': 'الركن الذكي',
    'f_park_d': 'احفظ مكان ركنك مع الطابق والمنطقة والملاحظات والصور والملاحظات الصوتية - واحصل على تذكيرات وعُد إلى سيارتك.',
    'f_maint_t': 'صيانة السيارة',
    'f_maint_d': 'تابع مواعيد الصيانة، واعرف ما هو مستحق أو متأخر، واحصل على تنبيه قبل موعده.',
    'f_weather_t': 'طقس يرافقك',
    'f_weather_d': 'اختر أي مدينة أو دع الطقس يتبع موقعك الحالي - على الهاتف وفي السيارة.',
    'f_videos_t': 'فيديوهاتي',
    'f_videos_d': 'أنشئ مكتبة من فيديوهات هاتفك: قوائم تشغيل، وترتيب بالسحب، وبحث، واستئناف، ومشغّل سلس.',
    'f_yt_t': 'يوتيوب والأطفال والموسيقى',
    'f_yt_d': 'شاهد واستمع مع مساحة يوتيوب كيدز الآمنة للعائلة ويوتيوب ميوزك، ومتصفح مدمج.',
    'f_iptv_t': 'IPTV وقوائم التشغيل',
    'f_iptv_d': 'أضف حسابات Xtream أو قوائم M3U، وتصفّح القنوات المباشرة والأفلام، وتابع من حيث توقفت.',
    'f_clock_t': 'معرض الساعات',
    'f_clock_d': 'عشرات التصاميم المذهلة للساعة على شاشة السيارة - من مدينة النيون إلى الأناقة الذهبية.',
    'f_theme_t': 'سمات على ذوقك',
    'f_theme_d': 'وضع فاتح أو داكن أو حسب النظام، ولوحات ألوان مختارة، وسمات للسيارة تناسب مزاجك.',
    'f_voice_t': 'المساعد الصوتي',
    'f_voice_d': 'ابحث في يوتيوب، أو ابدأ الملاحة في خرائط جوجل أو Waze، أو ابحث في الويب - بصوتك فقط.',
    'car_kicker': 'على شاشة سيارتك',
    'car_title': 'لوحة قيادة تبدو وكأنها صُنعت لسيارتك',
    'car_sub': 'يستخدم عفريت قوالب أندرويد أوتو الرسمية وواجهته الفاخرة الخاصة: مربعات كبيرة وواضحة وأزرار سهلة الوصول وسريعة القراءة.',
    'car_b1': 'راديو مباشر مع شعار المحطة والتحكم من المقود',
    'car_b2': 'السرعة والطقس والركن والصيانة بنظرة واحدة',
    'car_b3': 'معرض الساعات والصور والسمات لتخصيص المقصورة',
    'car_b4': 'تبدأ في السيارة وتكمل على الهاتف - متزامن دائمًا',
    'car_np': 'يُشغَّل الآن',
    'car_station': 'نايل إف إم',
    'car_live': 'مباشر',
    'car_t_radio': 'الراديو',
    'car_t_speed': 'السرعة',
    'car_t_weather': 'الطقس',
    'car_t_park': 'اعثر على سيارتي',
    'car_t_maint': 'الصيانة',
    'car_t_clock': 'الساعة',
    'car_t_gallery': 'المعرض',
    'car_t_theme': 'السمة',
    'park_kicker': 'الركن الذكي',
    'park_title': 'لن تُضيّع سيارتك بعد اليوم',
    'park_sub': 'لمسة واحدة تحفظ المكان. ويمكن لعفريت حفظه تلقائيًا عند فصل أندرويد أوتو.',
    'park_b1': 'الطابق والمنطقة ورقم المكان',
    'park_b2': 'التقط صورة بالكاميرا أو اختر من المعرض',
    'park_b3': 'ملاحظات صوتية ومكتوبة',
    'park_b4': 'مؤقت الركن المدفوع وتقدير التكلفة والتذكيرات',
    'park_b5': 'اتجاهات المشي إلى سيارتك ومشاركة موقعك',
    'park_card_title': 'مركونة · الطابق B3',
    'park_card_sub': 'المنطقة C · ساعة و12 دقيقة',
    'park_card_btn': 'امشِ إلى السيارة',
    'speed_kicker': 'السرعة برو',
    'speed_title': 'عدّادات تستحق النظر',
    'speed_sub': 'اختر من تصاميم وألوان كثيرة. ويظهر اختيارك على شاشة السيارة أيضًا.',
    'speed_b1': 'القصوى والمتوسطة والرحلة والاتجاه',
    'speed_b2': 'تنبيهات حدّ السرعة مع صوت',
    'speed_b3': 'رحلات وملخصات تلقائية',
    'kmh': 'كم/س',
    'theme_kicker': 'التخصيص',
    'theme_title': 'اجعله يشبهك تمامًا',
    'theme_sub': 'سبع لوحات ألوان، ووضعان فاتح وداكن، وثماني سمات للسيارة، ومعرض لتصاميم الساعة.',
    'how_kicker': 'طريقة العمل',
    'how_title': 'جاهز خلال دقيقة',
    'how_1_t': 'ثبّت عفريت',
    'how_1_d': 'نزّل التطبيق على هاتف أندرويد وابدأ تجربتك المجانية.',
    'how_2_t': 'اتصل بسيارتك',
    'how_2_d': 'بالكابل أو لاسلكيًا - يظهر عفريت في أندرويد أوتو.',
    'how_3_t': 'قُد بذكاء',
    'how_3_d': 'الراديو والسرعة والطقس والركن - جاهزة في كل رحلة.',
    'priv_kicker': 'الخصوصية والسلامة',
    'priv_title': 'صادق في تصميمه',
    'priv_1_t': 'فيديوهاتك تبقى على هاتفك',
    'priv_1_d': 'تقرأ «فيديوهاتي» الملفات من مكانها. لا يُرفع أي شيء - ولا تُنسخ إلا بطلبك.',
    'priv_2_t': 'أقل قدر من البيانات',
    'priv_2_d': 'بحث الطقس يرسل اسم المدينة الذي تكتبه فقط. ويُستخدم موقعك فقط عندما تختار ذلك.',
    'priv_3_t': 'مصمّم للطريق',
    'priv_3_d': 'يُشغَّل الفيديو على هاتفك. وفي السيارة يركّز عفريت على شاشات سهلة القراءة ومناسبة للسائق.',
    'faq_kicker': 'الأسئلة الشائعة',
    'faq_title': 'إجابات لأسئلتك',
    'q1': 'هل يعمل عفريت مع أندرويد أوتو؟',
    'a1': 'نعم. عفريت تطبيق لأندرويد أوتو بواجهة فاخرة خاصة، وراديو، وسرعة، وطقس، وركن، وصيانة، وساعات والمزيد.',
    'q3': 'هل العربية مدعومة بالكامل؟',
    'a3': 'نعم - كل الشاشات متوفرة بالعربية والإنجليزية مع اتجاه كامل من اليمين إلى اليسار.',
    'q4': 'هل توجد تجربة مجانية؟',
    'a4': 'نعم. ابدأ تجربة مجانية من التطبيق، ثم فعّل ترخيصًا لمواصلة استخدام عفريت.',
    'q5': 'هل يمكن للطقس استخدام موقعي؟',
    'a5': 'نعم. اختر أي مدينة، أو اختر «استخدام موقعي الحالي» ليتبعك الطقس - على الهاتف وفي السيارة.',
    'final_title': 'مستعد لقيادة أذكى؟',
    'final_sub': 'ثبّت عفريت، واتصل بسيارتك، واشعر بالفرق من أول رحلة.',
    'footer': 'عفريت · رفيقك الذكي في السيارة',
    'footer_note': 'أندرويد وأندرويد أوتو علامتان تجاريتان لشركة Google LLC.',
    // ---- الترخيص / الشراء
    'nav_pricing': 'الأسعار',
    'cta_buy': 'احصل على ترخيص مدى الحياة',
    'hero_price': 'ترخيص مدى الحياة بـ {price} · تدفع مرة واحدة بلا اشتراك',
    'trust_1': 'تجربة مجانية ليوم واحد (24 ساعة)',
    'price_kicker': 'أسعار بسيطة وواضحة',
    'price_title': 'اختر خطتك. واحصل على كل المزايا.',
    'price_sub': 'كل خطة تفتح التطبيق بالكامل - واجهة أندرويد أوتو والراديو والسرعة برو والركن والوسائط والمزيد. جرّبه مجانًا أولًا، ثم اختر الخطة التي تناسبك.',
    'plan_month': 'شهري',
    'plan_year': 'سنوي',
    'plan_life': 'ترخيص دائم',
    'per_month': 'شهريًا',
    'per_year': 'سنويًا',
    'per_life': 'مدى الحياة',
    'pf_all': 'كل المزايا مفعّلة',
    'pf_auto': 'واجهة أندرويد أوتو وشاشات السيارة',
    'pf_media': 'الراديو ويوتيوب وIPTV وفيديوهاتي',
    'cmp_kicker': 'التجربة مقابل الترخيص',
    'cmp_title': 'أعجبتك التجربة؟ احتفظ بالسحر.',
    'cmp_feature': 'ما تحصل عليه',
    'cmp_trial': 'تجربة مجانية',
    'cmp_pro': 'مرخّص',
    'cmp_r1': 'كل المزايا وشاشات السيارة',
    'cmp_r2': 'مدة الاستخدام',
    'cmp_r2_trial': '24 ساعة',
    'cmp_r2_pro': 'حتى مدى الحياة',
    'cmp_r3': 'تحديثات مجانية',
    'cmp_r5': 'يستمر بعد انتهاء التجربة',
    'conf_kicker': 'لماذا تشتري بثقة',
    'conf_title': 'صُمّم ليستحق كل قرش',
    'c1_t': 'جرّب قبل أن تشتري',
    'c1_d': 'ابدأ تجربة مجانية لمدة يوم واحد (24 ساعة) - بلا بطاقة دفع.',
    'c2_t': 'بلا فخاخ اشتراكات',
    'c2_d': 'مدى الحياة يعني مدى الحياة. دفعة واحدة بلا تجديد.',
    'c3_t': 'تحديثات مجانية',
    'c3_d': 'ساعات وسمات ومزايا جديدة تصلك دون أي تكلفة إضافية.',
    'c6_t': 'صُنع بعناية',
    'c6_d': 'ثنائي اللغة بالكامل، يحترم خصوصيتك، ومصمّم للسائقين.',
    'q6': 'أي خطة أختار؟',
    'a6': 'ابدأ بالتجربة المجانية لمدة 24 ساعة، ثم اختر الخطة الشهرية أو السنوية أو مدى الحياة (أفضل قيمة)، وراسلنا على واتساب لشراء الترخيص.',
    'q8': 'هل يمكنني استخدام ترخيص واحد على عدة هواتف؟',
    'a8': 'كل ترخيص يفعّل هاتفًا واحدًا.',
    'bar_title': 'جرّب عفريت أولًا',
    'bar_sub': 'تجربة مجانية 24 ساعة · خطط تبدأ من {monthly} شهريًا',
    'bar_btn': 'جرّب مجانًا',
    'currency': 'جنيه',
    'badge_best_value': 'أفضل قيمة',
    'price_currency_note': 'جميع الأسعار بالجنيه المصري.',
    'trial_cta': 'جرّب عفريت مجانًا الأول',
    'trial_cta_note': 'جرّب عفريت مجانًا لمدة 24 ساعة قبل الشراء. لا يلزم الشراء للتجربة.',
    'wa_cta': 'لشراء الترخيص تواصل معنا عبر واتساب',
    'wa_note': 'جاهز للشراء؟ راسلنا على واتساب لمعرفة تفاصيل الخطط وطرق الدفع.',
  },
};

// ============================================================================ app

class ShowcaseApp extends StatefulWidget {
  const ShowcaseApp({super.key});

  @override
  State<ShowcaseApp> createState() => _ShowcaseAppState();
}

class _ShowcaseAppState extends State<ShowcaseApp> {
  String lang = 'en';

  @override
  Widget build(BuildContext context) {
    final ar = lang == 'ar';
    return MaterialApp(
      title: 'Afreet - Your Smart Car Companion',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Brand.night0,
        colorScheme: ColorScheme.fromSeed(seedColor: Brand.violet, brightness: Brightness.dark, primary: Brand.gold),
        // Arabic gets a slightly taller line height; the browser supplies an Arabic font.
        textTheme: ThemeData.dark().textTheme.apply(bodyColor: Brand.text, displayColor: Brand.text),
      ),
      // Wraps the Navigator, so dialogs (checkout, trial) get the language and RTL too.
      builder: (context, child) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: _Strings(lang: lang, child: child!),
      ),
      home: ShowcasePage(onToggleLang: () => setState(() => lang = ar ? 'en' : 'ar')),
    );
  }
}

/// Gives every widget below access to the current language's texts: `S.of(context)['key']`.
class _Strings extends InheritedWidget {
  final String lang;
  const _Strings({required this.lang, required super.child});

  @override
  bool updateShouldNotify(_Strings old) => old.lang != lang;
}

class S {
  final String lang;
  const S(this.lang);
  static S of(BuildContext c) => S(c.dependOnInheritedWidgetOfExactType<_Strings>()?.lang ?? 'en');
  bool get ar => lang == 'ar';
  /// Text for [k], with the offer numbers ({price}, {monthly}, {days}) filled in.
  String operator [](String k) => (_t[lang]?[k] ?? _t['en']?[k] ?? k)
      .replaceAll('{price}', Offer.money(Offer.lifetime, lang))
      .replaceAll('{monthly}', Offer.money(Offer.monthly, lang))
      .replaceAll('{days}', '${Offer.trialDays}');

  /// Like `[]` but also fills custom {placeholders}.
  String f(String k, Map<String, String> v) => v.entries.fold(this[k], (str, e) => str.replaceAll('{${e.key}}', e.value));
}

// ============================================================================ page

class ShowcasePage extends StatefulWidget {
  final VoidCallback onToggleLang;
  const ShowcasePage({super.key, required this.onToggleLang});

  @override
  State<ShowcasePage> createState() => _ShowcasePageState();
}

class _ShowcasePageState extends State<ShowcasePage> {
  final _scroll = ScrollController();
  final _keys = {for (final k in ['early', 'features', 'car', 'parking', 'pricing', 'privacy', 'faq', 'get']) k: GlobalKey()};
  bool _scrolled = false;
  bool _showBar = false, _barClosed = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    final s = _scroll.offset > 12;
    // the sticky buy bar appears after the hero, and steps aside while a buying section is on screen
    final bar = !_barClosed && _scroll.offset > 900 && !_inView('pricing') && !_inView('get');
    if (s != _scrolled || bar != _showBar) setState(() {
      _scrolled = s;
      _showBar = bar;
    });
  }

  bool _inView(String k) {
    final ro = _keys[k]?.currentContext?.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return false;
    final top = ro.localToGlobal(Offset.zero).dy;
    return top < MediaQuery.sizeOf(context).height && top + ro.size.height > 0;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _go(String k) {
    final ctx = _keys[k]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 700), curve: Curves.easeInOutCubic, alignment: 0.02);
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return Scaffold(
      body: Stack(children: [
        const Positioned.fill(child: _Backdrop()),
        CustomScrollView(controller: _scroll, slivers: [
          SliverToBoxAdapter(child: SizedBox(height: w < 760 ? 72 : 84)),
          SliverToBoxAdapter(child: _Hero(onPrimary: () => _go('pricing'), onSecondary: () => _go('early'))),
          SliverToBoxAdapter(child: _Stats()),
          SliverToBoxAdapter(key: _keys['early'], child: const _EarlyAccess()),
          SliverToBoxAdapter(key: _keys['features'], child: const _Features()),
          const SliverToBoxAdapter(child: _InsideAfreet()),
          SliverToBoxAdapter(key: _keys['car'], child: const _CarSection()),
          SliverToBoxAdapter(key: _keys['parking'], child: const _ParkingSection()),
          const SliverToBoxAdapter(child: _SpeedSection()),
          const SliverToBoxAdapter(child: _ThemeSection()),
          const SliverToBoxAdapter(child: _HowItWorks()),
          SliverToBoxAdapter(child: _Pricing(key: _keys['pricing'], onTrial: () => _go('early'))),
          const SliverToBoxAdapter(child: _Compare()),
          const SliverToBoxAdapter(child: _Confidence()),
          SliverToBoxAdapter(key: _keys['privacy'], child: const _Privacy()),
          SliverToBoxAdapter(key: _keys['faq'], child: const _Faq()),
          SliverToBoxAdapter(child: _FinalCta(key: _keys['get'], onEarlyAccess: () => _go('early'))),
          const SliverToBoxAdapter(child: _Footer()),
          const SliverToBoxAdapter(child: SizedBox(height: 90)), // room for the sticky bar
        ]),
        Positioned(top: 0, left: 0, right: 0, child: _NavBar(scrolled: _scrolled, onNav: _go, onToggleLang: widget.onToggleLang)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            ignoring: !_showBar,
            child: AnimatedSlide(
              offset: _showBar ? Offset.zero : const Offset(0, 1.6),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              child: _StickyBuyBar(
                onBuy: () => _go('early'),
                onClose: () => setState(() {
                  _barClosed = true;
                  _showBar = false;
                }),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ============================================================================ layout helpers

/// Centered content column with responsive side padding.
class _Section extends StatelessWidget {
  final Widget child;
  final double top, bottom;
  const _Section({required this.child, this.top = 96, this.bottom = 0});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final pad = w < 600 ? 20.0 : w < 1000 ? 40.0 : 64.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, w < 760 ? top * 0.65 : top, pad, bottom),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1180), child: child)),
    );
  }
}

class _Kicker extends StatelessWidget {
  final String text;
  const _Kicker(this.text);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 22, height: 3, decoration: BoxDecoration(gradient: Brand.goldGradient, borderRadius: BorderRadius.circular(2))),
    const SizedBox(width: 10),
    Flexible(child: Text(text, style: TextStyle(color: Brand.gold, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: S.of(context).ar ? 0 : 2.2))),
  ]);
}

class _Heading extends StatelessWidget {
  final String kicker, title;
  final String? sub;
  final bool center;
  const _Heading({required this.kicker, required this.title, this.sub, this.center = true});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final align = center ? TextAlign.center : TextAlign.start;
    return Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
      _Kicker(kicker),
      const SizedBox(height: 14),
      Text(title, textAlign: align, style: TextStyle(fontSize: w < 600 ? 30 : 42, height: 1.18, fontWeight: FontWeight.w800, color: Brand.text)),
      if (sub != null) ...[
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Text(sub!, textAlign: align, style: const TextStyle(fontSize: 17, height: 1.6, color: Brand.text2)),
        ),
      ],
    ]);
  }
}

class _Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? glow;
  const _Glass({required this.child, this.padding = const EdgeInsets.all(24), this.radius = 24, this.glow});

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [(glow ?? Colors.white).withValues(alpha: glow == null ? 0.07 : 0.14), Colors.white.withValues(alpha: 0.02)],
      ),
      border: Border.all(color: Brand.stroke),
    ),
    child: child,
  );
}

/// Fades + slides its child in once, shortly after it is first built.
class _Reveal extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const _Reveal({required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: 650 + delayMs),
    curve: Interval(delayMs / (650 + delayMs), 1, curve: Curves.easeOutCubic),
    builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: c)),
    child: child,
  );
}

class _GoldButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool outline, expand;
  const _GoldButton({required this.label, required this.onTap, this.icon, this.outline = false, this.expand = false});

  @override
  State<_GoldButton> createState() => _GoldButtonState();
}

class _GoldButtonState extends State<_GoldButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final o = widget.outline;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          transform: Matrix4.translationValues(0, _hover ? -2 : 0, 0),
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
          decoration: BoxDecoration(
            gradient: o ? null : Brand.goldGradient,
            color: o ? Colors.white.withValues(alpha: _hover ? 0.10 : 0.05) : null,
            borderRadius: BorderRadius.circular(999),
            border: o ? Border.all(color: Brand.stroke) : null,
            boxShadow: o ? null : [BoxShadow(color: Brand.gold.withValues(alpha: _hover ? 0.55 : 0.35), blurRadius: _hover ? 30 : 22, offset: const Offset(0, 8))],
          ),
          child: Row(mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (widget.icon != null) ...[Icon(widget.icon, size: 20, color: o ? Brand.text : Brand.night0), const SizedBox(width: 10)],
            Flexible(child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: o ? Brand.text : Brand.night0))),
          ]),
        ),
      ),
    );
  }
}

// ============================================================================ backdrop + logo

class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Brand.night2, Brand.night1, Brand.night0], stops: [0, 0.35, 1]),
    ),
    child: CustomPaint(painter: _StarsPainter()),
  );
}

class _StarsPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final r = math.Random(7);
    final p = Paint();
    for (var i = 0; i < 90; i++) {
      p.color = Colors.white.withValues(alpha: 0.15 + r.nextDouble() * 0.45);
      c.drawCircle(Offset(r.nextDouble() * s.width, r.nextDouble() * s.height * 0.6), 0.6 + r.nextDouble() * 1.1, p);
    }
    c.drawCircle(
      Offset(s.width * 0.5, s.height * 0.05),
      s.width * 0.6,
      Paint()..shader = RadialGradient(colors: [Brand.violet.withValues(alpha: 0.28), Brand.violet.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: Offset(s.width * 0.5, s.height * 0.05), radius: s.width * 0.6)),
    );
  }

  @override
  bool shouldRepaint(_StarsPainter o) => false;
}

/// The Afreet app icon, drawn in code (gold road "A", magic swoosh, sparkles, night sky).
class AfreetIcon extends StatelessWidget {
  final double size;
  final bool glow;
  const AfreetIcon({super.key, this.size = 40, this.glow = false});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.28),
      boxShadow: glow ? [BoxShadow(color: Brand.gold.withValues(alpha: 0.35), blurRadius: size * 0.45, spreadRadius: size * 0.02)] : null,
    ),
    child: ClipRRect(borderRadius: BorderRadius.circular(size * 0.28), child: CustomPaint(painter: _IconPainter())),
  );
}

class _IconPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    // drawn in the 108-unit adaptive-icon space, cropped to the visible 18..90 area
    final s = size.width / 72;
    c.translate(-18 * s, -18 * s);
    final r = Rect.fromLTWH(0, 0, 108 * s, 108 * s);
    c.drawRect(r, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF241763), Color(0xFF120C33), Color(0xFF07060F)], stops: [0, 0.55, 1]).createShader(r));
    void glow(Offset o, double rad, Color col) =>
        c.drawCircle(o * s, rad * s, Paint()..shader = RadialGradient(colors: [col, col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: o * s, radius: rad * s)));
    glow(const Offset(54, 36), 58, const Color(0x8C7A45FF));
    glow(const Offset(54, 96), 46, const Color(0x6BFF8A3D));

    Paint stroke(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final a = Path()
      ..moveTo(31 * s, 81 * s)
      ..lineTo(54 * s, 27 * s)
      ..lineTo(77 * s, 81 * s);
    final swoosh = Path()
      ..moveTo(28 * s, 66 * s)
      ..quadraticBezierTo(50 * s, 49.5 * s, 84 * s, 55.5 * s)
      ..quadraticBezierTo(56 * s, 58.5 * s, 31 * s, 70.5 * s)
      ..close();
    c.drawPath(a, stroke(9)..color = const Color(0x88FFB547)..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 * s));
    c.drawPath(a, stroke(7.2)..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Brand.goldLight, Brand.gold, Brand.ember], stops: [0, 0.45, 1]).createShader(Rect.fromLTWH(26 * s, 24 * s, 56 * s, 60 * s)));
    final lane = Paint()..color = const Color(0xFFFFE7A8);
    var y = 79.0, len = 6.0, w = 3.0;
    while (y - len > 50) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH((54 - w / 2) * s, (y - len) * s, w * s, len * s), Radius.circular(w * s / 2)), lane);
      y -= len * 1.75;
      len *= 0.72;
      w *= 0.8;
    }
    c.drawPath(swoosh, Paint()..shader = const LinearGradient(colors: [Color(0x66FFC94D), Brand.goldLight, Colors.white], stops: [0, 0.45, 1]).createShader(Rect.fromLTWH(28 * s, 49 * s, 56 * s, 22 * s)));
    void sparkle(Offset o, double rr) {
      final p = Path();
      for (var i = 0; i < 8; i++) {
        final ang = -math.pi / 2 + i * math.pi / 4;
        final d = i.isEven ? rr : rr * 0.22;
        final pt = Offset(o.dx + math.cos(ang) * d, o.dy + math.sin(ang) * d) * s;
        i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
      }
      c.drawPath(p..close(), Paint()..color = const Color(0xFFFFF6DC));
    }

    sparkle(const Offset(73, 34), 7.5);
    sparkle(const Offset(36.5, 41), 3.6);
  }

  @override
  bool shouldRepaint(_IconPainter o) => false;
}

// ============================================================================ nav bar

class _NavBar extends StatelessWidget {
  final bool scrolled;
  final void Function(String) onNav;
  final VoidCallback onToggleLang;
  const _NavBar({required this.scrolled, required this.onNav, required this.onToggleLang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final compact = w < 1180; // links need room for the longer Arabic words too
    final links = [('features', s['nav_features']), ('car', s['nav_car']), ('parking', s['nav_parking']), ('pricing', s['nav_pricing']), ('privacy', s['nav_privacy']), ('faq', s['nav_faq'])];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: EdgeInsets.symmetric(horizontal: w < 600 ? 16 : 32, vertical: w < 760 ? 12 : 18),
      decoration: BoxDecoration(
        color: scrolled ? Brand.night0.withValues(alpha: 0.86) : Colors.transparent,
        border: Border(bottom: BorderSide(color: scrolled ? Brand.stroke : Colors.transparent)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Row(children: [
            const AfreetIcon(size: 40),
            const SizedBox(width: 12),
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(s['brand'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Brand.text, height: 1.1)),
                if (w >= 420) Text(s['tag'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Brand.text3)),
              ]),
            ),
            const SizedBox(width: 12),
            if (!compact)
            // links shrink (scale down) rather than overflow if a language needs more room
              Expanded(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (final (k, label) in links)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: TextButton(
                          onPressed: () => onNav(k),
                          style: TextButton.styleFrom(foregroundColor: Brand.text2, textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          child: Text(label),
                        ),
                      ),
                  ]),
                ),
              )
            else
              const Spacer(),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: onToggleLang,
              style: OutlinedButton.styleFrom(
                foregroundColor: Brand.text,
                side: const BorderSide(color: Brand.stroke),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              icon: const Icon(Icons.translate_rounded, size: 18),
              label: Text(s['lang']),
            ),
            if (w >= 560) ...[
              const SizedBox(width: 10),
              _GoldButton(label: s['get'], onTap: () => onNav('pricing')),
            ],
          ]),
        ),
      ),
    );
  }
}

// ============================================================================ hero

class _Hero extends StatelessWidget {
  final VoidCallback onPrimary, onSecondary;
  const _Hero({required this.onPrimary, required this.onSecondary});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 1000;
    final copy = Column(crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
      _Reveal(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: Brand.violet.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999), border: Border.all(color: Brand.violet.withValues(alpha: 0.4))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.directions_car_filled_rounded, size: 16, color: Brand.violetSoft),
            const SizedBox(width: 8),
            Flexible(child: Text(s['hero_badge'], style: const TextStyle(fontSize: 13.5, color: Brand.violetSoft, fontWeight: FontWeight.w600))),
          ]),
        ),
      ),
      const SizedBox(height: 22),
      _Reveal(
        delayMs: 80,
        child: ShaderMask(
          shaderCallback: (r) => const LinearGradient(colors: [Brand.text, Brand.goldLight, Brand.gold]).createShader(r),
          child: Text(s['hero_title'],
              textAlign: wide ? TextAlign.start : TextAlign.center,
              style: TextStyle(fontSize: w < 600 ? 38 : (wide ? 60 : 52), height: 1.12, fontWeight: FontWeight.w900, color: Colors.white)),
        ),
      ),
      const SizedBox(height: 22),
      _Reveal(
        delayMs: 160,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Text(s['hero_sub'], textAlign: wide ? TextAlign.start : TextAlign.center, style: const TextStyle(fontSize: 18, height: 1.65, color: Brand.text2)),
        ),
      ),
      const SizedBox(height: 32),
      _Reveal(
        delayMs: 240,
        child: Wrap(spacing: 14, runSpacing: 14, alignment: wide ? WrapAlignment.start : WrapAlignment.center, children: [
          _GoldButton(label: s['cta_buy'], icon: Icons.workspace_premium_rounded, onTap: onPrimary),
          _GoldButton(label: s['cta_primary'], icon: Icons.bolt_rounded, onTap: onSecondary, outline: true),
        ]),
      ),
      const SizedBox(height: 18),
      _Reveal(
        delayMs: 300,
        child: Text(s['hero_price'], textAlign: wide ? TextAlign.start : TextAlign.center, style: const TextStyle(fontSize: 14.5, color: Brand.goldLight, fontWeight: FontWeight.w600)),
      ),
      const SizedBox(height: 14),
      _Reveal(
        delayMs: 360,
        child: Wrap(spacing: 20, runSpacing: 10, alignment: wide ? WrapAlignment.start : WrapAlignment.center, children: [
          for (final (icon, k) in [(Icons.bolt_rounded, 'trust_1')])
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 18, color: Brand.green),
              const SizedBox(width: 6),
              Flexible(child: Text(s[k], style: const TextStyle(fontSize: 14, color: Brand.text2, fontWeight: FontWeight.w600))),
            ]),
        ]),
      ),
    ]);
    final visual = _Reveal(delayMs: 200, child: _HeroVisual(width: wide ? 520 : math.min(w - 40, 520)));
    return _Section(
      top: 40,
      child: wide
          ? Row(children: [Expanded(child: copy), const SizedBox(width: 40), visual])
          : Column(children: [copy, const SizedBox(height: 48), visual]),
    );
  }
}

/// Phone + car display mock-ups, drawn with widgets.
class _HeroVisual extends StatefulWidget {
  final double width;
  const _HeroVisual({required this.width});

  @override
  State<_HeroVisual> createState() => _HeroVisualState();
}

class _HeroVisualState extends State<_HeroVisual> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = Curves.easeInOut.transform(_c.value);
        return SizedBox(
          width: w,
          height: w * 0.86,
          child: Stack(clipBehavior: Clip.none, children: [
            // glow
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Brand.gold.withValues(alpha: 0.20 + 0.08 * t), Brand.violet.withValues(alpha: 0.10), Colors.transparent]),
                ),
              ),
            ),
            // car display
            PositionedDirectional(
              start: 0,
              top: w * 0.08 + 6 * t,
              child: _CarDisplay(width: w * 0.86),
            ),
            // phone
            PositionedDirectional(
              end: 0,
              top: w * 0.26 - 8 * t,
              child: _PhoneMock(width: w * 0.36),
            ),
          ]),
        );
      },
    );
  }
}

class _CarDisplay extends StatelessWidget {
  final double width;
  const _CarDisplay({required this.width});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final h = width * 0.5;
    final u = width / 440;
    Widget tile(IconData i, String label, Color c) => Expanded(
      child: Container(
        margin: EdgeInsets.all(4 * u),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(12 * u), border: Border.all(color: Brand.stroke)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(i, color: c, size: 22 * u),
          SizedBox(height: 4 * u),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10 * u, color: Brand.text2, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
    return Container(
      width: width,
      height: h,
      padding: EdgeInsets.all(12 * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22 * u),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1B1446), Color(0xFF0A0818)]),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 40, offset: const Offset(0, 20))],
      ),
      child: Column(children: [
        Row(children: [
          AfreetIcon(size: 26 * u),
          SizedBox(width: 8 * u),
          Text('9:41', style: TextStyle(fontSize: 22 * u, fontWeight: FontWeight.w300, color: Brand.text)),
          const Spacer(),
          Icon(Icons.wb_sunny_rounded, color: Brand.gold, size: 18 * u),
          SizedBox(width: 4 * u),
          Text('24°', style: TextStyle(fontSize: 14 * u, color: Brand.text)),
        ]),
        SizedBox(height: 8 * u),
        Expanded(
          flex: 5,
          child: Container(
            padding: EdgeInsets.all(10 * u),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14 * u),
              gradient: LinearGradient(colors: [Brand.violet.withValues(alpha: 0.35), Brand.violet.withValues(alpha: 0.08)]),
              border: Border.all(color: Brand.stroke),
            ),
            child: Row(children: [
              Container(
                width: 40 * u,
                height: 40 * u,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.goldGradient),
                child: Icon(Icons.radio_rounded, color: Brand.night0, size: 22 * u),
              ),
              SizedBox(width: 10 * u),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(s['car_np'], style: TextStyle(fontSize: 9 * u, color: Brand.gold, fontWeight: FontWeight.w800, letterSpacing: s.ar ? 0 : 1.4)),
                  Text(s['car_station'], style: TextStyle(fontSize: 15 * u, fontWeight: FontWeight.w700, color: Brand.text)),
                ]),
              ),
              _Equalizer(height: 20 * u),
              SizedBox(width: 8 * u),
              Icon(Icons.pause_circle_filled_rounded, color: Brand.text, size: 30 * u),
            ]),
          ),
        ),
        SizedBox(height: 4 * u),
        Expanded(
          flex: 6,
          child: Row(children: [
            tile(Icons.speed_rounded, s['car_t_speed'], Brand.gold),
            tile(Icons.cloud_rounded, s['car_t_weather'], const Color(0xFF7DD3FC)),
            tile(Icons.local_parking_rounded, s['car_t_park'], Brand.violetSoft),
            tile(Icons.build_rounded, s['car_t_maint'], const Color(0xFFFB7185)),
          ]),
        ),
      ]),
    );
  }
}

class _Equalizer extends StatefulWidget {
  final double height;
  const _Equalizer({required this.height});

  @override
  State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (var i = 0; i < 4; i++)
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          width: 3,
          height: widget.height * (0.3 + 0.7 * (0.5 + 0.5 * math.sin((_c.value + i * 0.23) * 2 * math.pi)).abs()),
          decoration: BoxDecoration(color: Brand.gold, borderRadius: BorderRadius.circular(2)),
        ),
    ]),
  );
}

class _PhoneMock extends StatelessWidget {
  final double width;
  const _PhoneMock({required this.width});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final u = width / 190;
    return Container(
      width: width,
      height: width * 2.05,
      padding: EdgeInsets.all(7 * u),
      decoration: BoxDecoration(
        color: const Color(0xFF05040B),
        borderRadius: BorderRadius.circular(30 * u),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16), width: 2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.7), blurRadius: 40, offset: const Offset(0, 24))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24 * u),
        child: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B1F7A), Color(0xFF120C33), Brand.night0])),
          padding: EdgeInsets.all(10 * u),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(height: 10 * u),
            Row(children: [AfreetIcon(size: 22 * u), const Spacer(), Icon(Icons.notifications_none_rounded, size: 16 * u, color: Brand.text2)]),
            SizedBox(height: 14 * u),
            Text(s.ar ? 'صباح الخير' : 'Good morning', style: TextStyle(fontSize: 17 * u, fontWeight: FontWeight.w800, color: Brand.text)),
            SizedBox(height: 10 * u),
            Center(child: SizedBox(width: 120 * u, height: 84 * u, child: CustomPaint(painter: _GaugePainter(0.62)))),
            Center(child: Text('62 ${s['kmh']}', style: TextStyle(fontSize: 12 * u, fontWeight: FontWeight.w700, color: Brand.text))),
            SizedBox(height: 10 * u),
            Expanded(
              child: GridView.count(
                crossAxisCount: 3,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 6 * u,
                crossAxisSpacing: 6 * u,
                children: [
                  for (final (i, c) in const [
                    (Icons.smart_display_rounded, Color(0xFFFF2D3D)),
                    (Icons.radio_rounded, Color(0xFFF59E0B)),
                    (Icons.live_tv_rounded, Color(0xFF8B5CF6)),
                    (Icons.video_library_rounded, Color(0xFFA855F7)),
                    (Icons.local_parking_rounded, Color(0xFF7C3AED)),
                    (Icons.schedule_rounded, Color(0xFF3B82F6)),
                  ])
                    Container(
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(10 * u)),
                      child: Icon(i, color: c, size: 18 * u),
                    ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Speedometer arc (0..1 of 0-200 km/h) with a gold sweep and ticks.
class _GaugePainter extends CustomPainter {
  final double v;
  _GaugePainter(this.v);

  @override
  void paint(Canvas c, Size s) {
    final center = Offset(s.width / 2, s.height * 0.92);
    final r = math.min(s.width / 2, s.height) * 0.9;
    final rect = Rect.fromCircle(center: center, radius: r);
    const start = math.pi, sweep = math.pi;
    c.drawArc(rect, start, sweep, false, Paint()..style = PaintingStyle.stroke..strokeWidth = r * 0.12..strokeCap = StrokeCap.round..color = Colors.white.withValues(alpha: 0.10));
    c.drawArc(
      rect,
      start,
      sweep * v,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.12
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(startAngle: math.pi, endAngle: 2 * math.pi, colors: [Color(0xFF52E5A0), Brand.gold, Brand.ember, Color(0xFFFF5A5A)]).createShader(rect),
    );
    final tick = Paint()..color = Colors.white.withValues(alpha: 0.35)..strokeWidth = math.max(1, r * 0.02);
    for (var i = 0; i <= 10; i++) {
      final a = start + sweep * i / 10;
      c.drawLine(center + Offset(math.cos(a), math.sin(a)) * r * 0.72, center + Offset(math.cos(a), math.sin(a)) * r * (i.isEven ? 0.62 : 0.67), tick);
    }
    final a = start + sweep * v;
    c.drawLine(center, center + Offset(math.cos(a), math.sin(a)) * r * 0.78, Paint()..color = Brand.goldLight..strokeWidth = math.max(1.5, r * 0.035)..strokeCap = StrokeCap.round);
    c.drawCircle(center, r * 0.07, Paint()..color = Brand.gold);
  }

  @override
  bool shouldRepaint(_GaugePainter o) => o.v != v;
}

// ============================================================================ stats

class _Stats extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final items = [('30,000+', s['stat_1']), ('36', s['stat_2']), ('7', s['stat_3']), ('2', s['stat_4'])];
    return _Section(
      top: 56,
      child: _Glass(
        padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
        child: LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth < 560 ? 2 : 4;
          final cw = box.maxWidth / cols;
          return Wrap(children: [
            for (final (n, label) in items)
              SizedBox(
                width: cw,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  child: Column(children: [
                    ShaderMask(
                      shaderCallback: (r) => Brand.goldGradient.createShader(r),
                      child: Text(n, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Colors.white)),
                    ),
                    const SizedBox(height: 4),
                    Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: Brand.text2)),
                  ]),
                ),
              ),
          ]);
        }),
      ),
    );
  }
}

// ============================================================================ features

class _Features extends StatelessWidget {
  const _Features();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final list = [
      (Icons.dashboard_customize_rounded, 'f_auto', const Color(0xFF8B5CF6)),
      (Icons.radio_rounded, 'f_radio', const Color(0xFFF59E0B)),
      (Icons.speed_rounded, 'f_speed', const Color(0xFF22D3EE)),
      (Icons.local_parking_rounded, 'f_park', const Color(0xFFA78BFA)),
      (Icons.build_circle_rounded, 'f_maint', const Color(0xFFFB7185)),
      (Icons.wb_sunny_rounded, 'f_weather', const Color(0xFFFFC94D)),
      (Icons.video_library_rounded, 'f_videos', const Color(0xFFA855F7)),
      (Icons.smart_display_rounded, 'f_yt', const Color(0xFFFF2D3D)),
      (Icons.live_tv_rounded, 'f_iptv', const Color(0xFF3B82F6)),
      (Icons.schedule_rounded, 'f_clock', const Color(0xFF34D399)),
      (Icons.palette_rounded, 'f_theme', const Color(0xFFEC4899)),
      (Icons.mic_rounded, 'f_voice', const Color(0xFFF97316)),
    ];
    return _Section(
      child: Column(children: [
        _Heading(kicker: s['feat_kicker'], title: s['feat_title']),
        const SizedBox(height: 48),
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= 1000 ? 3 : box.maxWidth >= 640 ? 2 : 1;
          const gap = 18.0;
          final cw = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (var i = 0; i < list.length; i++) SizedBox(width: cw, child: _Reveal(delayMs: 40 * (i % 6), child: _FeatureCard(icon: list[i].$1, title: s['${list[i].$2}_t'], body: s['${list[i].$2}_d'], color: list[i].$3))),
          ]);
        }),
      ]),
    );
  }
}

class _FeatureCard extends StatefulWidget {
  final IconData icon;
  final String title, body;
  final Color color;
  const _FeatureCard({required this.icon, required this.title, required this.body, required this.color});

  @override
  State<_FeatureCard> createState() => _FeatureCardState();
}

class _FeatureCardState extends State<_FeatureCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hover = true),
    onExit: (_) => setState(() => _hover = false),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      transform: Matrix4.translationValues(0, _hover ? -4 : 0, 0),
      constraints: const BoxConstraints(minHeight: 214),
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [widget.color.withValues(alpha: _hover ? 0.20 : 0.11), Colors.white.withValues(alpha: 0.02)],
        ),
        border: Border.all(color: _hover ? widget.color.withValues(alpha: 0.55) : Brand.stroke),
        boxShadow: _hover ? [BoxShadow(color: widget.color.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 12))] : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(colors: [widget.color, Color.lerp(widget.color, Colors.black, 0.35)!]),
            boxShadow: [BoxShadow(color: widget.color.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: Icon(widget.icon, color: Colors.white, size: 28),
        ),
        const SizedBox(height: 18),
        Text(widget.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Brand.text)),
        const SizedBox(height: 8),
        Text(widget.body, style: const TextStyle(fontSize: 15, height: 1.6, color: Brand.text2)),
      ]),
    ),
  );
}

// ============================================================================ car section

class _Bullet extends StatelessWidget {
  final String text;
  final IconData icon;
  const _Bullet(this.text, {this.icon = Icons.check_circle_rounded});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: Brand.gold, size: 22),
      const SizedBox(width: 12),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 16.5, height: 1.5, color: Brand.text))),
    ]),
  );
}

/// Two columns on wide screens (text | visual, swap with [flip]); stacked on phones.
class _Split extends StatelessWidget {
  final Widget text, visual;
  final bool flip;
  const _Split({required this.text, required this.visual, this.flip = false});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 960;
    if (!wide) return Column(children: [text, const SizedBox(height: 40), visual]);
    final a = Expanded(child: text), b = Expanded(child: Center(child: visual));
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: flip ? [b, const SizedBox(width: 56), a] : [a, const SizedBox(width: 56), b]);
  }
}

class _CarSection extends StatelessWidget {
  const _CarSection();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    Widget tile(IconData i, String label, Color c) => Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(16), border: Border.all(color: Brand.stroke)),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.withValues(alpha: 0.18)),
          child: Icon(i, color: c, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Brand.text))),
      ]),
    );
    final screen = Container(
      constraints: const BoxConstraints(maxWidth: 560),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1B1446), Color(0xFF0A0818)]),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14), width: 3),
        boxShadow: [BoxShadow(color: Brand.violet.withValues(alpha: 0.25), blurRadius: 60, offset: const Offset(0, 20))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const AfreetIcon(size: 30),
          const SizedBox(width: 10),
          const Text('9:41', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w300, color: Brand.text)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(12)),
            child: const Row(children: [
              Icon(Icons.wb_sunny_rounded, color: Brand.gold, size: 18),
              SizedBox(width: 6),
              Text('24°C', style: TextStyle(color: Brand.text, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(colors: [Brand.violet.withValues(alpha: 0.40), Brand.violet.withValues(alpha: 0.10)]),
            border: Border.all(color: Brand.stroke),
          ),
          child: Row(children: [
            Container(
              width: 54,
              height: 54,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.goldGradient),
              child: const Icon(Icons.radio_rounded, color: Brand.night0, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Wrap: on narrow phones the LIVE badge moves under the label instead of overflowing
                Wrap(spacing: 8, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(s['car_np'], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: Brand.gold, fontWeight: FontWeight.w800, letterSpacing: s.ar ? 0 : 1.4)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0xFFFF4D4D), borderRadius: BorderRadius.circular(4)),
                    child: Text(s['car_live'], style: const TextStyle(fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.w900)),
                  ),
                ]),
                const SizedBox(height: 2),
                Text(s['car_station'], style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Brand.text)),
              ]),
            ),
            const _Equalizer(height: 26),
            const SizedBox(width: 10),
            const Icon(Icons.skip_previous_rounded, color: Brand.text2, size: 28),
            const Icon(Icons.pause_circle_filled_rounded, color: Brand.text, size: 40),
            const Icon(Icons.skip_next_rounded, color: Brand.text2, size: 28),
          ]),
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: w < 480 ? 2 : 4,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: w < 480 ? 2.6 : 1.7,
          children: [
            tile(Icons.speed_rounded, s['car_t_speed'], Brand.gold),
            tile(Icons.cloud_rounded, s['car_t_weather'], const Color(0xFF7DD3FC)),
            tile(Icons.local_parking_rounded, s['car_t_park'], Brand.violetSoft),
            tile(Icons.build_rounded, s['car_t_maint'], const Color(0xFFFB7185)),
            tile(Icons.schedule_rounded, s['car_t_clock'], const Color(0xFF34D399)),
            tile(Icons.photo_library_rounded, s['car_t_gallery'], const Color(0xFF60A5FA)),
            tile(Icons.palette_rounded, s['car_t_theme'], const Color(0xFFEC4899)),
            tile(Icons.radio_rounded, s['car_t_radio'], const Color(0xFFF59E0B)),
          ],
        ),
      ]),
    );
    return _Section(
      child: _Split(
        text: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Heading(kicker: s['car_kicker'], title: s['car_title'], sub: s['car_sub'], center: false),
          const SizedBox(height: 28),
          _Bullet(s['car_b1'], icon: Icons.radio_rounded),
          _Bullet(s['car_b2'], icon: Icons.speed_rounded),
          _Bullet(s['car_b3'], icon: Icons.palette_rounded),
          _Bullet(s['car_b4'], icon: Icons.sync_rounded),
        ]),
        visual: screen,
      ),
    );
  }
}

// ============================================================================ parking

class _ParkingSection extends StatelessWidget {
  const _ParkingSection();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final card = Container(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          height: 360,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Brand.stroke),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1C1650), Color(0xFF0B0A1C)]),
          ),
          child: ClipRRect(borderRadius: BorderRadius.circular(28), child: CustomPaint(painter: _MapPainter(), size: Size.infinite)),
        ),
        Positioned(
          left: 18,
          right: 18,
          bottom: 18,
          child: _Glass(
            padding: const EdgeInsets.all(16),
            radius: 20,
            glow: Brand.violet,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: const LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFF5B21B6)])),
                  child: const Icon(Icons.local_parking_rounded, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s['park_card_title'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Brand.text)),
                    Text(s['park_card_sub'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, color: Brand.text2)),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {},
                  style: FilledButton.styleFrom(backgroundColor: Brand.gold, foregroundColor: Brand.night0, padding: const EdgeInsets.symmetric(vertical: 14)),
                  icon: const Icon(Icons.directions_walk_rounded, size: 18),
                  label: Text(s['park_card_btn']),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
    return _Section(
      child: _Split(
        flip: true,
        text: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Heading(kicker: s['park_kicker'], title: s['park_title'], sub: s['park_sub'], center: false),
          const SizedBox(height: 28),
          _Bullet(s['park_b1'], icon: Icons.layers_rounded),
          _Bullet(s['park_b2'], icon: Icons.photo_camera_rounded),
          _Bullet(s['park_b3'], icon: Icons.mic_rounded),
          _Bullet(s['park_b4'], icon: Icons.timer_rounded),
          _Bullet(s['park_b5'], icon: Icons.directions_walk_rounded),
        ]),
        visual: card,
      ),
    );
  }
}

/// Stylised night map: street grid, a walking route and the parked-car pin.
class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final street = Paint()..color = Colors.white.withValues(alpha: 0.07)..strokeWidth = 10;
    final minor = Paint()..color = Colors.white.withValues(alpha: 0.04)..strokeWidth = 5;
    for (var x = -40.0; x < s.width + 40; x += 70) {
      c.drawLine(Offset(x, 0), Offset(x + 60, s.height), minor);
    }
    for (var y = 30.0; y < s.height; y += 64) {
      c.drawLine(Offset(0, y), Offset(s.width, y + 18), street);
    }
    final route = Path()
      ..moveTo(s.width * 0.18, s.height * 0.62)
      ..cubicTo(s.width * 0.35, s.height * 0.40, s.width * 0.50, s.height * 0.50, s.width * 0.70, s.height * 0.22);
    for (final m in route.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 14) {
        c.drawPath(m.extractPath(d, d + 7), Paint()..color = Brand.gold..strokeWidth = 4..style = PaintingStyle.stroke..strokeCap = StrokeCap.round);
      }
    }
    c.drawCircle(Offset(s.width * 0.18, s.height * 0.62), 9, Paint()..color = const Color(0xFF60A5FA));
    c.drawCircle(Offset(s.width * 0.18, s.height * 0.62), 18, Paint()..color = const Color(0x3360A5FA));
    final pin = Offset(s.width * 0.70, s.height * 0.22);
    c.drawCircle(pin, 34, Paint()..color = Brand.violet.withValues(alpha: 0.25));
    c.drawCircle(pin, 20, Paint()..shader = const LinearGradient(colors: [Color(0xFFA78BFA), Color(0xFF6D28D9)]).createShader(Rect.fromCircle(center: pin, radius: 20)));
    final tp = TextPainter(text: const TextSpan(text: 'P', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, pin - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_MapPainter o) => false;
}

// ============================================================================ speed

class _SpeedSection extends StatefulWidget {
  const _SpeedSection();

  @override
  State<_SpeedSection> createState() => _SpeedSectionState();
}

class _SpeedSectionState extends State<_SpeedSection> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 5))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final gauge = AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final v = 0.18 + 0.6 * Curves.easeInOutSine.transform(_c.value);
        return Container(
          width: 380,
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: const RadialGradient(colors: [Color(0xFF221A55), Color(0xFF0A0818)], radius: 1.1),
            border: Border.all(color: Brand.stroke),
            boxShadow: [BoxShadow(color: Brand.gold.withValues(alpha: 0.12), blurRadius: 60)],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 320, height: 180, child: CustomPaint(painter: _GaugePainter(v))),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text('${(v * 200).round()}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: Brand.text, height: 1)),
              const SizedBox(width: 8),
              Text(s['kmh'], style: const TextStyle(fontSize: 18, color: Brand.text2)),
            ]),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              for (final (k, val) in [(s.ar ? 'القصوى' : 'MAX', '148'), (s.ar ? 'المتوسط' : 'AVG', '72'), (s.ar ? 'الرحلة' : 'TRIP', '38.4')])
                Column(children: [
                  Text(k, style: TextStyle(fontSize: 11, color: Brand.gold, fontWeight: FontWeight.w800, letterSpacing: s.ar ? 0 : 1.2)),
                  const SizedBox(height: 4),
                  Text(val, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Brand.text)),
                ]),
            ]),
          ]),
        );
      },
    );
    return _Section(
      child: _Split(
        text: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Heading(kicker: s['speed_kicker'], title: s['speed_title'], sub: s['speed_sub'], center: false),
          const SizedBox(height: 28),
          _Bullet(s['speed_b1'], icon: Icons.analytics_rounded),
          _Bullet(s['speed_b2'], icon: Icons.notifications_active_rounded),
          _Bullet(s['speed_b3'], icon: Icons.route_rounded),
        ]),
        visual: FittedBox(fit: BoxFit.scaleDown, child: gauge),
      ),
    );
  }
}

// ============================================================================ themes

class _ThemeSection extends StatefulWidget {
  const _ThemeSection();

  @override
  State<_ThemeSection> createState() => _ThemeSectionState();
}

class _ThemeSectionState extends State<_ThemeSection> {
  // the app's accent palettes: Brand, Ocean, Emerald, Royal, Sunset, Rose, Midnight
  static const _palettes = [Color(0xFF8B5CF6), Color(0xFF0EA5E9), Color(0xFF10B981), Color(0xFFA21CAF), Color(0xFFF97316), Color(0xFFEC4899), Color(0xFF4F5B93)];
  int _sel = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final accent = _palettes[_sel];
    return _Section(
      child: Column(children: [
        _Heading(kicker: s['theme_kicker'], title: s['theme_title'], sub: s['theme_sub']),
        const SizedBox(height: 36),
        Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
          for (var i = 0; i < _palettes.length; i++)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => setState(() => _sel = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _palettes[i],
                    border: Border.all(color: _sel == i ? Colors.white : Colors.transparent, width: 3),
                    boxShadow: [BoxShadow(color: _palettes[i].withValues(alpha: _sel == i ? 0.7 : 0.3), blurRadius: _sel == i ? 24 : 10)],
                  ),
                  child: _sel == i ? const Icon(Icons.check_rounded, color: Colors.white) : null,
                ),
              ),
            ),
        ]),
        const SizedBox(height: 36),
        AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          constraints: const BoxConstraints(maxWidth: 820),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [accent.withValues(alpha: 0.35), Brand.night1]),
            border: Border.all(color: accent.withValues(alpha: 0.5)),
            boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.25), blurRadius: 50)],
          ),
          child: Wrap(spacing: 16, runSpacing: 16, alignment: WrapAlignment.center, children: [
            for (final (i, n) in const [(Icons.schedule_rounded, '10:08'), (Icons.speed_rounded, '88'), (Icons.wb_sunny_rounded, '24°'), (Icons.radio_rounded, 'FM')])
              Container(
                width: 160,
                height: 110,
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(20), border: Border.all(color: Brand.stroke)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(i, color: accent, size: 30),
                  const SizedBox(height: 8),
                  Text(n, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Brand.text)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

// ============================================================================ how it works

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final steps = [(Icons.download_rounded, 'how_1'), (Icons.cable_rounded, 'how_2'), (Icons.directions_car_filled_rounded, 'how_3')];
    return _Section(
      child: Column(children: [
        _Heading(kicker: s['how_kicker'], title: s['how_title']),
        const SizedBox(height: 44),
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= 860 ? 3 : 1;
          const gap = 18.0;
          final cw = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (var i = 0; i < steps.length; i++)
              SizedBox(
                width: cw,
                child: _Glass(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.goldGradient),
                        child: Text('${i + 1}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Brand.night0)),
                      ),
                      const Spacer(),
                      Icon(steps[i].$1, color: Brand.violetSoft, size: 30),
                    ]),
                    const SizedBox(height: 20),
                    Text(s['${steps[i].$2}_t'], style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Brand.text)),
                    const SizedBox(height: 8),
                    Text(s['${steps[i].$2}_d'], style: const TextStyle(fontSize: 15.5, height: 1.6, color: Brand.text2)),
                  ]),
                ),
              ),
          ]);
        }),
      ]),
    );
  }
}

// ============================================================================ privacy

class _Privacy extends StatelessWidget {
  const _Privacy();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final items = [(Icons.lock_rounded, 'priv_1', Brand.green), (Icons.shield_moon_rounded, 'priv_2', const Color(0xFF7DD3FC)), (Icons.health_and_safety_rounded, 'priv_3', Brand.gold)];
    return _Section(
      child: _Glass(
        padding: const EdgeInsets.all(36),
        radius: 32,
        glow: Brand.violet,
        child: Column(children: [
          _Heading(kicker: s['priv_kicker'], title: s['priv_title']),
          const SizedBox(height: 36),
          LayoutBuilder(builder: (context, box) {
            final cols = box.maxWidth >= 860 ? 3 : 1;
            const gap = 28.0;
            final cw = (box.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(spacing: gap, runSpacing: gap, children: [
              for (final (icon, k, c) in items)
                SizedBox(
                  width: cw,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(icon, color: c, size: 34),
                    const SizedBox(height: 14),
                    Text(s['${k}_t'], style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800, color: Brand.text)),
                    const SizedBox(height: 8),
                    Text(s['${k}_d'], style: const TextStyle(fontSize: 15.5, height: 1.6, color: Brand.text2)),
                  ]),
                ),
            ]);
          }),
        ]),
      ),
    );
  }
}

// ============================================================================ FAQ

class _Faq extends StatelessWidget {
  const _Faq();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return _Section(
      child: Column(children: [
        _Heading(kicker: s['faq_kicker'], title: s['faq_title']),
        const SizedBox(height: 36),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(children: [
            for (final i in const [1, 3, 4, 5, 6, 8])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                // Material (not a coloured Container) so the tile's ripple stays visible
                child: Material(
                  color: Brand.card,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Brand.stroke)),
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      key: PageStorageKey('faq-$i-${s.lang}'),
                      tilePadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
                      childrenPadding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
                      iconColor: Brand.gold,
                      collapsedIconColor: Brand.text2,
                      title: Text(s['q$i'], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Brand.text)),
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(s['a$i'], style: const TextStyle(fontSize: 15.5, height: 1.65, color: Brand.text2)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

// ============================================================================ final CTA + footer

class _FinalCta extends StatelessWidget {
  final VoidCallback onEarlyAccess;
  const _FinalCta({super.key, required this.onEarlyAccess});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    return _Section(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 56, horizontal: w < 600 ? 22 : 48),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(36),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3B1F8A), Color(0xFF1A1145), Color(0xFF3A1E12)]),
          border: Border.all(color: Brand.gold.withValues(alpha: 0.35)),
          boxShadow: [BoxShadow(color: Brand.gold.withValues(alpha: 0.18), blurRadius: 80)],
        ),
        child: Column(children: [
          const AfreetIcon(size: 96, glow: true),
          const SizedBox(height: 26),
          Text(s['final_title'], textAlign: TextAlign.center, style: TextStyle(fontSize: w < 600 ? 30 : 40, fontWeight: FontWeight.w900, color: Brand.text, height: 1.2)),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Text(s['final_sub'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, height: 1.6, color: Brand.text2)),
          ),
          const SizedBox(height: 30),
          Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
            _GoldButton(label: s['trial_cta'], icon: Icons.bolt_rounded, onTap: onEarlyAccess),
            _GoldButton(label: s['wa_cta'], icon: Icons.chat_rounded, onTap: () => openExternalUrl(whatsappUrl(s.lang)), outline: true),
          ]),
        ]),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return _Section(
      top: 72,
      bottom: 40,
      child: Column(children: [
        const Divider(color: Brand.stroke),
        const SizedBox(height: 22),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const AfreetIcon(size: 28),
          const SizedBox(width: 10),
          Flexible(child: Text('${s['footer']}  ·  © ${DateTime.now().year}', style: const TextStyle(color: Brand.text2, fontSize: 14))),
        ]),
        const SizedBox(height: 8),
        Text(s['footer_note'], textAlign: TextAlign.center, style: const TextStyle(color: Brand.text3, fontSize: 12.5)),
      ]),
    );
  }
}

// ============================================================================ pricing

/// Three plans (EGP). Journey: compare plans -> try Afreet free first (primary) -> buy via WhatsApp (secondary).
/// No online payment on the website: purchases are arranged on WhatsApp.
class _Pricing extends StatelessWidget {
  final VoidCallback onTrial;
  const _Pricing({super.key, required this.onTrial});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return _Section(
      child: Column(children: [
        _Heading(kicker: s['price_kicker'], title: s['price_title'], sub: s['price_sub']),
        const SizedBox(height: 52),
        LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 900;
          Widget card(Plan p) => _PlanCard(key: ValueKey('plan-${p.name}'), plan: p, fill: wide);
          if (wide) {
            // Yearly sits in the middle: it is the highlighted best-value plan.
            return IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: card(Plan.month)),
                const SizedBox(width: 20),
                Expanded(child: card(Plan.year)),
                const SizedBox(width: 20),
                Expanded(child: card(Plan.lifetime)),
              ]),
            );
          }
          return Column(children: [card(Plan.month), const SizedBox(height: 18), card(Plan.year), const SizedBox(height: 18), card(Plan.lifetime)]);
        }),
        const SizedBox(height: 14),
        Text(s['price_currency_note'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: Brand.text3, fontWeight: FontWeight.w600)),
        const SizedBox(height: 36),
        _PricingCtas(onTrial: onTrial),
      ]),
    );
  }
}

/// Primary: free trial (existing early-access flow). Secondary: WhatsApp to buy a license.
class _PricingCtas extends StatelessWidget {
  final VoidCallback onTrial;
  const _PricingCtas({required this.onTrial});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: _Glass(
        padding: EdgeInsets.all(narrow ? 22 : 32),
        radius: 28,
        glow: Brand.gold,
        child: Column(children: [
          SizedBox(
            width: narrow ? double.infinity : null,
            child: KeyedSubtree(
              key: const ValueKey('pricing-trial-cta'),
              child: _GoldButton(label: s['trial_cta'], icon: Icons.bolt_rounded, expand: narrow, onTap: onTrial),
            ),
          ),
          const SizedBox(height: 10),
          Text(s['trial_cta_note'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, height: 1.5, color: Brand.text2)),
          const SizedBox(height: 22),
          const Divider(color: Brand.stroke, height: 1),
          const SizedBox(height: 22),
          Text(s['wa_note'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, height: 1.5, color: Brand.text2)),
          const SizedBox(height: 12),
          SizedBox(
            width: narrow ? double.infinity : null,
            child: KeyedSubtree(
              key: const ValueKey('pricing-whatsapp-cta'),
              child: _GoldButton(
                label: s['wa_cta'],
                icon: Icons.chat_rounded,
                outline: true,
                expand: narrow,
                onTap: () => openExternalUrl(whatsappUrl(s.lang)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PlanCard extends StatefulWidget {
  final Plan plan;
  final bool fill;
  const _PlanCard({super.key, required this.plan, required this.fill});

  @override
  State<_PlanCard> createState() => _PlanCardState();
}

class _PlanCardState extends State<_PlanCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = widget.plan;
    final featured = p == Plan.lifetime; // best value
    final accent = featured ? Brand.gold : Brand.violetSoft;
    const features = ['pf_all', 'pf_auto', 'pf_media'];
    final amount = Text('${p.price}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 46, height: 1, fontWeight: FontWeight.w900, color: Colors.white));

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hover ? -6 : 0, 0),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: featured
                ? const [Color(0xFF3B1F8A), Color(0xFF1A1145), Color(0xFF3A1E12)]
                : [Colors.white.withValues(alpha: _hover ? 0.10 : 0.06), Colors.white.withValues(alpha: 0.02)],
          ),
          border: Border.all(color: featured ? Brand.gold : Brand.stroke, width: featured ? 2 : 1),
          boxShadow: [
            if (featured || _hover) BoxShadow(color: accent.withValues(alpha: _hover ? 0.32 : 0.2), blurRadius: 44, offset: const Offset(0, 18)),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (featured) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(gradient: Brand.goldGradient, borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.star_rounded, size: 15, color: Brand.night0),
                const SizedBox(width: 5),
                Flexible(child: Text(s['badge_best_value'], style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: Brand.night0, letterSpacing: s.ar ? 0 : 0.8))),
              ]),
            ),
            const SizedBox(height: 16),
          ],
          Text(s[p.nameKey], style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Brand.text)),
          const SizedBox(height: 18),
          // price + currency + billing period, e.g. "499 EGP per year" / "499 جنيه سنويًا"
          Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, runSpacing: 4, children: [
            featured ? ShaderMask(shaderCallback: (r) => Brand.goldGradient.createShader(r), child: amount) : amount,
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(s['currency'], style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: featured ? Brand.gold : Brand.text)),
            ),
            Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(s[p.periodKey], style: const TextStyle(fontSize: 15, color: Brand.text2))),
          ]),
          const SizedBox(height: 22),
          const Divider(color: Brand.stroke, height: 1),
          const SizedBox(height: 20),
          for (final k in features)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.check_circle_rounded, size: 20, color: accent),
                const SizedBox(width: 10),
                Expanded(child: Text(s[k], style: const TextStyle(fontSize: 15, height: 1.4, color: Brand.text))),
              ]),
            ),
          if (widget.fill) const Spacer(),
        ]),
      ),
    );
  }
}

// ============================================================================ guarantee / compare / confidence

class _Compare extends StatelessWidget {
  const _Compare();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    // each cell is either a bool (check / cross) or a string
    final rows = <(String, Object, Object)>[
      ('cmp_r1', true, true),
      ('cmp_r2', s['cmp_r2_trial'], s['cmp_r2_pro']),
      ('cmp_r3', false, true),
      ('cmp_r5', false, true),
    ];
    Widget cell(Object v, bool pro) => Center(
      child: v is bool
          ? Icon(v ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 24, color: v ? (pro ? Brand.gold : Brand.green) : Brand.text3.withValues(alpha: 0.6))
          : Text(v as String, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: pro ? Brand.gold : Brand.text2)),
    );
    Widget row(Widget a, Widget b, Widget c, {bool header = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(border: header ? null : const Border(top: BorderSide(color: Brand.stroke))),
      child: Row(children: [Expanded(flex: 5, child: a), Expanded(flex: 3, child: b), Expanded(flex: 3, child: c)]),
    );
    const head = TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Brand.text3);
    return _Section(
      child: Column(children: [
        _Heading(kicker: s['cmp_kicker'], title: s['cmp_title']),
        const SizedBox(height: 36),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Stack(children: [
            // gold highlight behind the "Licensed" column (same 5:3:3 split as the rows, minus row padding)
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(children: [
                  const Spacer(flex: 8),
                  Expanded(
                    flex: 3,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: Brand.gold.withValues(alpha: 0.07),
                        border: Border.all(color: Brand.gold.withValues(alpha: 0.35)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            _Glass(
              padding: EdgeInsets.zero,
              child: Column(children: [
                row(
                  Text(s['cmp_feature'], style: head),
                  Center(child: Text(s['cmp_trial'], textAlign: TextAlign.center, style: head)),
                  Center(child: Text(s['cmp_pro'], textAlign: TextAlign.center, style: head.copyWith(color: Brand.gold))),
                  header: true,
                ),
                for (final (k, a, b) in rows)
                  row(Text(s[k], style: const TextStyle(fontSize: 15.5, color: Brand.text, fontWeight: FontWeight.w600)), cell(a, false), cell(b, true)),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Confidence extends StatelessWidget {
  const _Confidence();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final items = [
      (Icons.timer_rounded, 'c1', const Color(0xFF22D3EE)),
      (Icons.all_inclusive_rounded, 'c2', Brand.gold),
      (Icons.system_update_rounded, 'c3', const Color(0xFFA78BFA)),
      (Icons.favorite_rounded, 'c6', const Color(0xFFFB7185)),
    ];
    return _Section(
      child: Column(children: [
        _Heading(kicker: s['conf_kicker'], title: s['conf_title']),
        const SizedBox(height: 40),
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= 1000 ? 3 : box.maxWidth >= 640 ? 2 : 1;
          const gap = 18.0;
          final cw = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final (icon, k, c) in items)
              SizedBox(
                width: cw,
                child: _Glass(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(icon, color: c, size: 30),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s['${k}_t'], style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, color: Brand.text)),
                        const SizedBox(height: 6),
                        Text(s['${k}_d'], style: const TextStyle(fontSize: 14.5, height: 1.55, color: Brand.text2)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ]);
        }),
      ]),
    );
  }
}

// ============================================================================ sticky buy bar

class _StickyBuyBar extends StatelessWidget {
  final VoidCallback onBuy, onClose;
  const _StickyBuyBar({required this.onBuy, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 10),
              decoration: BoxDecoration(
                color: const Color(0xF2120E2C),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Brand.gold.withValues(alpha: 0.35)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 40, offset: const Offset(0, 12))],
              ),
              child: Row(children: [
                if (w >= 400) ...[const AfreetIcon(size: 40), const SizedBox(width: 12)],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(s['bar_title'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Brand.text)),
                    Text(s['bar_sub'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Brand.text2)),
                  ]),
                ),
                const SizedBox(width: 10),
                _GoldButton(label: s['bar_btn'], icon: w >= 480 ? Icons.lock_open_rounded : null, onTap: onBuy),
                IconButton(onPressed: onClose, icon: const Icon(Icons.close_rounded, size: 20), color: Brand.text3),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================ shared form field

class _EmailField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? helper, error;
  final ValueChanged<String> onChanged;
  final VoidCallback? onSubmit;
  const _EmailField({required this.controller, required this.label, required this.onChanged, this.helper, this.error, this.onSubmit});

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));
    return TextField(
      controller: controller,
      keyboardType: TextInputType.emailAddress,
      textDirection: TextDirection.ltr,
      autofillHints: const [AutofillHints.email],
      onChanged: onChanged,
      onSubmitted: (_) => onSubmit?.call(),
      style: const TextStyle(color: Brand.text, fontSize: 16),
      cursorColor: Brand.gold,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        errorText: error,
        hintText: 'you@gmail.com',
        hintStyle: const TextStyle(color: Brand.text3),
        labelStyle: const TextStyle(color: Brand.text2),
        floatingLabelStyle: const TextStyle(color: Brand.gold),
        helperStyle: const TextStyle(color: Brand.text3),
        prefixIcon: const Icon(Icons.alternate_email_rounded, color: Brand.text3),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: b(Brand.stroke),
        enabledBorder: b(Brand.stroke),
        focusedBorder: b(Brand.gold, 1.6),
      ),
    );
  }
}

// ============================================================================ early access

class _EarlyAccess extends StatefulWidget {
  const _EarlyAccess();

  @override
  State<_EarlyAccess> createState() => _EarlyAccessState();
}

class _EarlyAccessState extends State<_EarlyAccess> {
  final _email = TextEditingController();
  bool _busy = false;
  bool _invalid = false;
  EarlyAccessOutcome? _outcome;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return; // one request at a time
    if (!isValidEmail(_email.text)) {
      setState(() {
        _invalid = true;
        _outcome = null;
      });
      return;
    }
    final lang = S.of(context).lang;
    setState(() {
      _busy = true;
      _invalid = false;
      _outcome = null;
    });
    final r = await earlyAccessClient.submit(email: _email.text, locale: lang);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r == EarlyAccessOutcome.invalidEmail) {
        _invalid = true;
      } else {
        _outcome = r;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 960;

    final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Kicker(s['ea_kicker']),
      const SizedBox(height: 14),
      Text(s['ea_title'], style: TextStyle(fontSize: w < 600 ? 28 : 36, height: 1.2, fontWeight: FontWeight.w900, color: Brand.text)),
      const SizedBox(height: 12),
      Text(s['ea_sub'], style: const TextStyle(fontSize: 17, height: 1.6, color: Brand.text2)),
      const SizedBox(height: 26),
      Text(s['ea_steps'], style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Brand.text3)),
      const SizedBox(height: 12),
      for (final (i, icon, k) in [(1, Icons.mark_email_read_rounded, 'ea_s1'), (2, Icons.download_rounded, 'ea_s2')])
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Brand.green.withValues(alpha: 0.16), border: Border.all(color: Brand.green.withValues(alpha: 0.5))),
              child: Text('$i', style: const TextStyle(fontWeight: FontWeight.w900, color: Brand.green)),
            ),
            const SizedBox(width: 12),
            Icon(icon, size: 20, color: Brand.text2),
            const SizedBox(width: 10),
            Expanded(child: Text(s[k], style: const TextStyle(fontSize: 15.5, height: 1.4, color: Brand.text))),
          ]),
        ),
    ]);

    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      KeyedSubtree(
        key: const ValueKey('ea-email'),
        child: _EmailField(
          controller: _email,
          label: s['ea_label'],
          helper: s['ea_hint'],
          error: _invalid ? s['ea_invalid'] : null,
          onChanged: (_) {
            if (_invalid || _outcome != null) {
              setState(() {
                _invalid = false;
                _outcome = null;
              });
            }
          },
          onSubmit: _submit,
        ),
      ),
      const SizedBox(height: 16),
      Semantics(
        button: true,
        enabled: !_busy,
        child: KeyedSubtree(
          key: const ValueKey('ea-submit'),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: _busy ? 0.75 : 1,
            child: _GoldButton(
              label: _busy ? s['ea_loading'] : s['ea_btn'],
              icon: _busy ? Icons.hourglass_top_rounded : Icons.rocket_launch_rounded,
              expand: true,
              onTap: _submit,
            ),
          ),
        ),
      ),
      if (_busy) ...[
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: const LinearProgressIndicator(minHeight: 3, color: Brand.gold, backgroundColor: Brand.stroke),
        ),
      ],
      AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        child: _outcome == null ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(top: 16), child: _EarlyAccessResult(outcome: _outcome!)),
      ),
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.lock_outline_rounded, size: 15, color: Brand.text3)),
        const SizedBox(width: 8),
        Expanded(child: Text(s['ea_privacy'], style: const TextStyle(fontSize: 12.5, height: 1.5, color: Brand.text3))),
      ]),
    ]);

    return _Section(
      top: 72,
      child: _Glass(
        padding: EdgeInsets.all(w < 600 ? 22 : 40),
        radius: 32,
        glow: Brand.green,
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: copy),
                const SizedBox(width: 48),
                Expanded(child: form),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [copy, const SizedBox(height: 24), form]),
      ),
    );
  }
}

class _EarlyAccessResult extends StatelessWidget {
  final EarlyAccessOutcome outcome;
  const _EarlyAccessResult({required this.outcome});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final (Color color, IconData icon, String text, String? extra) = switch (outcome) {
      EarlyAccessOutcome.invited => (Brand.green, Icons.check_circle_rounded, s['ea_success'], s['ea_spam']),
      EarlyAccessOutcome.alreadyRegistered => (Brand.gold, Icons.mark_email_read_rounded, s['ea_duplicate'], s['ea_spam']),
      EarlyAccessOutcome.captchaFailed => (const Color(0xFFFF6B6B), Icons.error_outline_rounded, s['ea_captcha'], null),
      EarlyAccessOutcome.rateLimited => (const Color(0xFFFF6B6B), Icons.timer_outlined, s['ea_rate'], null),
      _ => (const Color(0xFFFF6B6B), Icons.error_outline_rounded, s['ea_error'], null),
    };
    return Semantics(
      key: const ValueKey('ea-result'),
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text, style: const TextStyle(fontSize: 15.5, height: 1.45, fontWeight: FontWeight.w700, color: Brand.text)),
              if (extra != null) ...[
                const SizedBox(height: 4),
                Text(extra, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Brand.text2)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

// ============================================================================ inside afreet (real app screenshots)

/// One supplied screenshot of Afreet on a car display (file in assets/screenshots/).
/// [aspect] = image width / height, measured from the file, so the frame never distorts it.
/// Captions come from the text table: `shot_KEY_t` (title) and `shot_KEY_d` (one line).
class _Shot {
  final String file, key;
  final double aspect;
  const _Shot(this.file, this.aspect, this.key);
}

/// Captions describe only what is visible in each image.
const List<_Shot> _shots = [
  _Shot('assets/screenshots/dashboard-wide.jpeg', 1448 / 1086, 'dashboard'),
  _Shot('assets/screenshots/home-tall.jpeg', 1086 / 1448, 'home'),
  _Shot('assets/screenshots/clock-flip.jpeg', 1448 / 1086, 'flip'),
  _Shot('assets/screenshots/clock-hour-scale.jpeg', 1448 / 1086, 'hourscale'),
  _Shot('assets/screenshots/clock-analog.jpeg', 1086 / 1448, 'analog'),
  _Shot('assets/screenshots/clock-energy-ring.jpeg', 1086 / 1448, 'ring'),
  _Shot('assets/screenshots/1.jpeg', 1080 / 2340, '1'),
  _Shot('assets/screenshots/2.jpeg', 1080 / 2340, '2'),
  _Shot('assets/screenshots/3.jpeg', 1080 / 2340, '3'),
  _Shot('assets/screenshots/4.jpeg', 1080 / 2340, '4'),
  _Shot('assets/screenshots/5.jpeg', 1080 / 2340, '5'),
  _Shot('assets/screenshots/6.jpeg', 1080 / 2340, '6'),
  _Shot('assets/screenshots/7.jpeg', 1080 / 2340, '7'),
  _Shot('assets/screenshots/8.jpeg', 1080 / 2340, '8'),
  _Shot('assets/screenshots/9.jpeg', 1080 / 2340, '9'),
  _Shot('assets/screenshots/10.jpeg', 1080 / 2340, '10'),
];

class _InsideAfreet extends StatelessWidget {
  const _InsideAfreet();

  @override
  Widget build(BuildContext context) {
    const shots = _shots;
    if (shots.isEmpty) return const SizedBox.shrink(); // hidden until real screenshots exist
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final cardH = w < 600 ? 360.0 : 460.0; // card height; width follows each image's own ratio
    return _Section(
      child: Column(children: [
        _Heading(kicker: s['inside_kicker'], title: s['inside_title'], sub: s['inside_sub']),
        const SizedBox(height: 40),
        SizedBox(
          height: cardH + 130,
          // drag with touch, mouse or trackpad; Directionality makes the row start on the right in Arabic
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad}),
            child: ListView.separated(
              key: const ValueKey('inside-afreet-list'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              itemCount: shots.length,
              separatorBuilder: (_, _) => const SizedBox(width: 22),
              // builder = lazy: only screenshots near the viewport are built and loaded
              itemBuilder: (context, i) => Align(alignment: Alignment.topCenter, child: _ShotCard(shot: shots[i], maxHeight: cardH)),
            ),
          ),
        ),
      ]),
    );
  }
}

class _ShotCard extends StatelessWidget {
  final _Shot shot;
  final double maxHeight;
  const _ShotCard({required this.shot, required this.maxHeight});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final vw = MediaQuery.sizeOf(context).width;
    // same height for every card where possible; a wide image never exceeds ~85% of the screen width
    var h = maxHeight;
    var w = h * shot.aspect;
    final maxW = vw * 0.85;
    if (w > maxW) {
      w = maxW;
      h = w / shot.aspect;
    }
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      key: ValueKey('shot-${shot.key}'),
      width: w,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [BoxShadow(color: Brand.violet.withValues(alpha: 0.30), blurRadius: 36, offset: const Offset(0, 16))],
          ),
          // border painted on top (foreground) so it takes no layout space: the image keeps the exact w x h
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Brand.gold.withValues(alpha: 0.45), width: 1.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SizedBox(
              width: w,
              height: h,
              child: Image.asset(
                shot.file,
                key: ValueKey('shot-image-${shot.key}'),
                fit: BoxFit.contain, // the box has the image's own ratio: no crop, no stretch
                cacheWidth: (w * dpr).round(), // decode at display size
                semanticLabel: s['shot_${shot.key}_t'],
                errorBuilder: (_, _, _) => const ColoredBox(color: Brand.night1, child: Center(child: Icon(Icons.image_not_supported_rounded, color: Brand.text3))),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(s['shot_${shot.key}_t'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Brand.text)),
        const SizedBox(height: 4),
        Text(s['shot_${shot.key}_d'], maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.45, color: Brand.text2)),
      ]),
    );
  }
}
