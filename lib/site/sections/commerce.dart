// Commercial sections: the Android Auto experience (every tile on the car home screen, verified in
// the app's car/HomeScreen.kt) and Contact & Support (WhatsApp, the only verified contact channel).
import 'package:flutter/material.dart';

import '../brand.dart';
import '../i18n.dart';
import '../nav.dart';
import '../widgets.dart';
import 'gallery.dart';

// ============================================================================ Android Auto

/// Car home tiles by group: (copy id, icon, parked-only). Source: HomeScreen.kt tiles(), plus the
/// car voice screen (CarVoiceScreen.kt) and Car SOS (CarSosScreen.kt).
const _aaGroups = <(String, List<(String, IconData, bool)>)>[
  ('watch', [
    ('youtube', Icons.smart_display_rounded, false),
    ('kids', Icons.child_care_rounded, false),
    ('music', Icons.library_music_rounded, false),
    ('iptv', Icons.live_tv_rounded, false),
    ('videos', Icons.video_library_rounded, false),
    ('radio', Icons.radio_rounded, false),
    ('podcasts', Icons.podcasts_rounded, false),
    ('ambient', Icons.waves_rounded, false),
    ('web', Icons.language_rounded, false),
  ]),
  ('road', [
    ('speed', Icons.speed_rounded, false),
    ('weather', Icons.wb_sunny_rounded, false),
    ('parking', Icons.local_parking_rounded, false),
    ('fuel', Icons.local_gas_station_rounded, false),
    ('maint', Icons.build_circle_rounded, false),
  ]),
  ('style', [
    ('clock', Icons.watch_later_rounded, false),
    ('theme', Icons.palette_rounded, false),
    ('panorama', Icons.panorama_wide_angle_rounded, false),
    ('gallery', Icons.photo_library_rounded, false),
  ]),
  ('play', [
    ('voice', Icons.mic_rounded, false),
    ('sos', Icons.sos_rounded, false),
    ('quiz', Icons.quiz_rounded, true),
  ]),
];

class AndroidAutoSection extends StatelessWidget {
  const AndroidAutoSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 1024;
    final photo = Reveal(
      child: ScrollTilt3D(
        child: Tilt3D(
          maxTilt: 0.08,
          radius: BorderRadius.circular(28),
          child: _CarDisplay(onTap: () => openGalleryViewer(context, allShots, 0, heroTag: 'aa-display')),
        ),
      ),
    );
    final tiles = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, (g, items)) in _aaGroups.indexed)
        Reveal(
          delay: Duration(milliseconds: 60 * i),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['aa_g_$g'].toUpperCase(), style: const TextStyle(fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w700, color: Brand.neonSoft)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (id, icon, parked) in items) _Tile(key: ValueKey('aa-$id'), label: s['aa_t_$id'], icon: icon, note: parked ? s['aa_parked'] : null),
              ]),
            ]),
          ),
        ),
    ]);
    return Section(
      top: 120,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['aa_kicker'], title: s['aa_title'], sub: s['aa_sub'], center: true)),
        const SizedBox(height: 48),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 11, child: photo),
            const SizedBox(width: 40),
            Expanded(flex: 9, child: tiles),
          ])
        else ...[
          photo,
          const SizedBox(height: 32),
          tiles,
        ],
        const SizedBox(height: 18),
        Reveal(
          child: Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 12, children: [
            PrimaryButton(key: const ValueKey('aa-get'), label: s['cta_get'], icon: Icons.arrow_forward_rounded, onTap: () => getApp(context, 'android_auto')),
            GhostButton(key: const ValueKey('aa-license'), label: s['cta_choose_license'], icon: Icons.workspace_premium_rounded, onTap: () => unlockPremium(context, 'android_auto')),
          ]),
        ),
      ]),
    );
  }
}

/// The real dashboard photo in a slim "car display" bezel.
class _CarDisplay extends StatelessWidget {
  final VoidCallback onTap;
  const _CarDisplay({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Semantics(
          button: true,
          image: true,
          label: s['hero_img'],
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A3A31), Color(0xFF0B120E)]),
              boxShadow: [
                BoxShadow(color: Brand.neon.withValues(alpha: 0.18), blurRadius: 80, spreadRadius: -20),
                BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 40, offset: const Offset(0, 24)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: AspectRatio(
                aspectRatio: 1448 / 1086,
                child: Hero(
                  tag: 'aa-display',
                  child: Image.asset('assets/screenshots/dashboard-wide.jpeg', fit: BoxFit.cover, cacheWidth: 1400, filterQuality: FilterQuality.medium),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final String label;
  final IconData icon;
  final String? note;
  const _Tile({super.key, required this.label, required this.icon, this.note});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Brand.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Brand.stroke),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: Brand.neon),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.text)),
          if (note != null) ...[
            const SizedBox(width: 8),
            Text('· $note', style: const TextStyle(fontSize: 12, color: Brand.gold)),
          ],
        ]),
      );
}

// ============================================================================ Contact & Support

class SupportSection extends StatelessWidget {
  const SupportSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 900;
    Widget channel(String key, IconData icon, String t, String d, Widget button) => Glass(
          key: ValueKey(key),
          padding: const EdgeInsets.all(26),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 28, color: Brand.neon),
            const SizedBox(height: 14),
            Text(t, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Brand.text)),
            const SizedBox(height: 6),
            Text(d, style: const TextStyle(fontSize: 14.5, height: 1.5, color: Brand.text2)),
            const SizedBox(height: 18),
            button,
          ]),
        );
    final channels = [
      channel('sp-wa', Icons.chat_rounded, s['sp_wa_t'], s['sp_wa_d'],
          PrimaryButton(key: const ValueKey('sp-wa-btn'), label: s['sp_wa_btn'], icon: Icons.arrow_forward_rounded, compact: true, onTap: () => openWhatsApp(context, 'support'))),
      channel('sp-web', Icons.language_rounded, s['sp_web_t'], s['sp_web_d'],
          GhostButton(key: const ValueKey('sp-faq-btn'), label: s['sp_web_btn'], compact: true, onTap: () => SiteNav.goTo(context, 'faq'))),
    ];
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['sp_kicker'], title: s['sp_title'], sub: s['sp_sub'], center: true)),
        const SizedBox(height: 44),
        if (wide)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: Reveal(child: channels[0])),
              const SizedBox(width: 16),
              Expanded(child: Reveal(child: channels[1])),
            ]),
          )
        else ...[
          Reveal(child: channels[0]),
          const SizedBox(height: 14),
          Reveal(child: channels[1]),
        ],
        const SizedBox(height: 36),
        Reveal(
          child: Glass(
            key: const ValueKey('sp-fixes'),
            padding: const EdgeInsets.all(26),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.build_rounded, size: 20, color: Brand.gold),
                const SizedBox(width: 10),
                Text(s['sp_fix_t'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Brand.text)),
              ]),
              const SizedBox(height: 16),
              for (final i in [1, 2, 3, 4])
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s['sp_f${i}_q'], style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Brand.text)),
                    const SizedBox(height: 4),
                    Text(s['sp_f${i}_a'], style: const TextStyle(fontSize: 14.5, height: 1.5, color: Brand.text2)),
                  ]),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}
