// AFREET DRIVE - verified feature inventory.
//
// Every entry was checked against the app source (C:\dev\afreet_carplay: Flutter lib/ + Kotlin
// android/.../com/aacarplayaa/app/). Copy for each feature lives in i18n.dart under
// f_<id>_n (name), f_<id>_h (headline), f_<id>_b (value), f_<id>_s (real-world scenario).
//
// Availability: the whole Android Auto experience is unlocked by an active 24-hour trial or a
// license (car UI locks otherwise - RecoverySession / LicenseLockedScreen), so verified features
// are "premium" (included in the free trial). Experimental work is marked "inDevelopment".
import 'package:flutter/material.dart';

enum Avail { premium, inDevelopment }

/// Drawn illustration used when no real screenshot shows the feature.
enum Art { none, gauge, wave, map, bars, countdown, equalizer, score }

class FeatureCategory {
  final String id;
  final IconData icon;
  const FeatureCategory(this.id, this.icon);
}

class Feature {
  final String id, cat;
  final IconData icon;

  /// Real screenshot (assets/screenshots/...). [phone] = 1080x2340 phone capture, else car display.
  final String? shot;
  final bool phone;
  final Art art;
  final Avail avail;
  const Feature(this.id, this.cat, this.icon, {this.shot, this.phone = false, this.art = Art.none, this.avail = Avail.premium});
}

const categories = <FeatureCategory>[
  FeatureCategory('media', Icons.play_circle_fill_rounded),
  FeatureCategory('auto', Icons.dashboard_customize_rounded),
  FeatureCategory('intel', Icons.auto_awesome_rounded),
  FeatureCategory('drive', Icons.speed_rounded),
  FeatureCategory('safety', Icons.health_and_safety_rounded),
  FeatureCategory('util', Icons.widgets_rounded),
  FeatureCategory('style', Icons.palette_rounded),
  FeatureCategory('connect', Icons.sync_alt_rounded),
];

const features = <Feature>[
  // ---- Android Auto experience
  Feature('car_home', 'auto', Icons.space_dashboard_rounded, shot: 'assets/screenshots/dashboard-wide.jpeg'),
  Feature('tall', 'auto', Icons.stay_current_portrait_rounded, shot: 'assets/screenshots/home-tall.jpeg'),
  Feature('handoff', 'auto', Icons.cast_connected_rounded, shot: 'assets/screenshots/7.jpeg', phone: true),
  Feature('tools', 'auto', Icons.apps_rounded, shot: 'assets/screenshots/8.jpeg', phone: true),

  // ---- on-device intelligence (deterministic, no cloud AI)
  Feature('voice', 'intel', Icons.mic_rounded, shot: 'assets/screenshots/9.jpeg', phone: true, art: Art.wave),
  Feature('drive_intel', 'intel', Icons.insights_rounded, art: Art.score),
  Feature('fuel_voice', 'intel', Icons.record_voice_over_rounded, art: Art.wave),

  // ---- driving
  Feature('speed', 'drive', Icons.speed_rounded, shot: 'assets/screenshots/2.jpeg', phone: true, art: Art.gauge),
  Feature('car_layout', 'drive', Icons.view_quilt_rounded, shot: 'assets/screenshots/1.jpeg', phone: true),
  Feature('home_layouts', 'auto', Icons.dashboard_rounded, shot: 'assets/screenshots/phone-layouts.jpeg', phone: true),
  Feature('trips', 'drive', Icons.route_rounded, art: Art.gauge),
  Feature('fuel', 'drive', Icons.local_gas_station_rounded, art: Art.bars),
  Feature('maintenance', 'drive', Icons.build_circle_rounded),

  // ---- safety
  Feature('sos', 'safety', Icons.sos_rounded, shot: 'assets/screenshots/3.jpeg', phone: true, art: Art.countdown),
  Feature('alerts', 'safety', Icons.notifications_active_rounded, art: Art.gauge),

  // ---- entertainment
  Feature('youtube', 'media', Icons.smart_display_rounded, shot: 'assets/screenshots/dashboard-wide.jpeg'),
  Feature('kids', 'media', Icons.child_care_rounded),
  Feature('radio', 'media', Icons.radio_rounded, art: Art.equalizer),
  Feature('podcasts', 'media', Icons.podcasts_rounded, shot: 'assets/screenshots/phone-podcasts.jpeg', phone: true, art: Art.equalizer),
  Feature('iptv', 'media', Icons.live_tv_rounded),
  Feature('videos', 'media', Icons.video_library_rounded),
  Feature('ambient', 'media', Icons.waves_rounded, shot: 'assets/screenshots/phone-ambient.jpeg', phone: true, art: Art.wave),
  Feature('quiz', 'media', Icons.quiz_rounded, art: Art.score),

  // ---- smart utilities
  Feature('parking', 'util', Icons.local_parking_rounded, shot: 'assets/screenshots/phone-parking.jpeg', phone: true, art: Art.map),
  Feature('weather', 'util', Icons.wb_sunny_rounded),
  Feature('navigate', 'util', Icons.navigation_rounded),
  Feature('adhkar', 'util', Icons.menu_book_rounded),
  Feature('browser', 'util', Icons.language_rounded),
  Feature('trip_wallet', 'util', Icons.account_balance_wallet_rounded),

  // ---- personalization
  Feature('clocks', 'style', Icons.watch_later_rounded, shot: 'assets/screenshots/clock-flip.jpeg'),
  Feature('clock_sport', 'style', Icons.timer_rounded, shot: 'assets/screenshots/5.jpeg', phone: true),
  Feature('home_designs', 'style', Icons.auto_awesome_mosaic_rounded),
  Feature('car_wallpaper', 'style', Icons.wallpaper_rounded),
  Feature('panorama', 'style', Icons.panorama_wide_angle_rounded),
  Feature('themes', 'style', Icons.palette_rounded),
  Feature('cinematic', 'style', Icons.movie_filter_rounded),
  Feature('languages', 'style', Icons.translate_rounded),

  // ---- connectivity
  Feature('sync', 'connect', Icons.sync_rounded),
  Feature('controls', 'connect', Icons.settings_remote_rounded),
  Feature('offline', 'connect', Icons.cloud_off_rounded),
  Feature('data_usage', 'connect', Icons.data_usage_rounded),
  Feature('help', 'connect', Icons.help_center_rounded),
  Feature('car_screen', 'connect', Icons.splitscreen_rounded, avail: Avail.inDevelopment),
];

List<Feature> featuresIn(String cat) => [for (final f in features) if (f.cat == cat) f];
