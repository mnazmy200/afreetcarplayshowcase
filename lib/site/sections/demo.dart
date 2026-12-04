// Interactive dashboard demonstration: a phone that sends screens to a simulated car display.
// Clearly labelled as a simulation with sample data - it is never connected to a vehicle.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../analytics.dart';
import '../art.dart';
import '../brand.dart';
import '../i18n.dart';
import '../widgets.dart';

enum DemoScreen { home, speed, radio, parking, sos, clock }

extension on DemoScreen {
  IconData get icon => switch (this) {
        DemoScreen.home => Icons.home_rounded,
        DemoScreen.speed => Icons.speed_rounded,
        DemoScreen.radio => Icons.radio_rounded,
        DemoScreen.parking => Icons.local_parking_rounded,
        DemoScreen.sos => Icons.sos_rounded,
        DemoScreen.clock => Icons.watch_later_rounded,
      };
  String get key => 'dm_s_$name';
}

class DemoSection extends StatefulWidget {
  const DemoSection({super.key});

  @override
  State<DemoSection> createState() => _DemoSectionState();
}

class _DemoSectionState extends State<DemoSection> {
  DemoScreen _screen = DemoScreen.home;
  int _pulse = 0; // bumps when the phone sends something (connection animation)

  void _open(DemoScreen d, String via) {
    track('demo_screen_view', {'screen': d.name, 'via': via});
    setState(() {
      _screen = d;
      if (via == 'phone') _pulse++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 1024;

    final car = _CarDisplay(screen: _screen, onOpen: (d) => _open(d, 'car'));
    final phone = _PhoneRemote(selected: _screen, onSend: (d) => _open(d, 'phone'));

    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['dm_kicker'], title: s['dm_title'], sub: s['dm_sub'], center: true)),
        const SizedBox(height: 48),
        Reveal(
          child: wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  SizedBox(width: 250, child: phone),
                  SizedBox(width: 70, child: _Link(pulse: _pulse)),
                  Expanded(child: car),
                ])
              : Column(children: [car, const SizedBox(height: 18), phone]),
        ),
        const SizedBox(height: 22),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.info_outline_rounded, size: 15, color: Brand.text3),
          const SizedBox(width: 8),
          Flexible(child: Text(s['dm_disclaimer'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Brand.text3))),
        ]),
      ]),
    );
  }
}

// ============================================================================ phone

class _PhoneRemote extends StatelessWidget {
  final DemoScreen selected;
  final ValueChanged<DemoScreen> onSend;
  const _PhoneRemote({required this.selected, required this.onSend});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 1024;
    final buttons = [
      for (final d in DemoScreen.values)
        _RemoteButton(key: ValueKey('demo-phone-${d.name}'), icon: d.icon, label: s[d.key], selected: d == selected, onTap: () => onSend(d), compact: !wide),
    ];
    if (!wide) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.smartphone_rounded, size: 16, color: Brand.text3),
          const SizedBox(width: 8),
          Text('${s['dm_phone']} · ${s['dm_send']}', style: const TextStyle(fontSize: 13, color: Brand.text3)),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: buttons),
      ]);
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(36),
        color: const Color(0xFF0E1412),
        border: Border.all(color: Brand.strokeHi),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 40, offset: const Offset(0, 20))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 70, height: 5, decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(9)))),
        const SizedBox(height: 16),
        const Center(child: LogoMark(size: 28)),
        const SizedBox(height: 8),
        Text(s['dm_phone'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Brand.text2, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(s['dm_send'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Brand.text3)),
        const SizedBox(height: 14),
        for (final b in buttons) Padding(padding: const EdgeInsets.only(bottom: 8), child: b),
      ]),
    );
  }
}

class _RemoteButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool selected, compact;
  final VoidCallback onTap;
  const _RemoteButton({super.key, required this.icon, required this.label, required this.selected, required this.onTap, this.compact = false});

  @override
  State<_RemoteButton> createState() => _RemoteButtonState();
}

class _RemoteButtonState extends State<_RemoteButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return Semantics(
      button: true,
      selected: sel,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: widget.compact ? 10 : 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: sel ? Brand.neon.withValues(alpha: 0.13) : Colors.white.withValues(alpha: _hover ? 0.07 : 0.035),
              border: Border.all(color: sel ? Brand.neon.withValues(alpha: 0.55) : Brand.stroke),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(widget.icon, size: 18, color: sel ? Brand.neon : Brand.text2),
              const SizedBox(width: 10),
              if (widget.compact)
                Text(widget.label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: sel ? Brand.text : Brand.text2))
              else
                Expanded(child: Text(widget.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: sel ? Brand.text : Brand.text2))),
              if (!widget.compact) Icon(Icons.cast_rounded, size: 15, color: sel ? Brand.neon : Brand.text3),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Animated data pulse between phone and car.
class _Link extends StatelessWidget {
  final int pulse;
  const _Link({required this.pulse});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: 40,
          child: TweenAnimationBuilder<double>(
            key: ValueKey(pulse),
            tween: Tween(begin: 0, end: 1),
            duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 700),
            curve: Curves.easeInOutCubic,
            builder: (_, t, _) => CustomPaint(painter: _LinkPainter(t, Directionality.of(context) == TextDirection.rtl)),
          ),
        ),
      );
}

class _LinkPainter extends CustomPainter {
  final double t;
  final bool rtl;
  _LinkPainter(this.t, this.rtl);

  @override
  void paint(Canvas canvas, Size s) {
    final y = s.height / 2;
    for (var x = 4.0; x < s.width - 4; x += 8) {
      canvas.drawCircle(Offset(x, y), 1.4, Paint()..color = Brand.strokeHi);
    }
    if (t < 1) {
      final x = rtl ? s.width * (1 - t) : s.width * t;
      canvas.drawCircle(Offset(x, y), 5, Paint()..color = Brand.neon);
      canvas.drawCircle(Offset(x, y), 12, Paint()..color = Brand.neon.withValues(alpha: 0.25));
    }
  }

  @override
  bool shouldRepaint(_LinkPainter o) => o.t != t;
}

// ============================================================================ car display

class _CarDisplay extends StatelessWidget {
  final DemoScreen screen;
  final ValueChanged<DemoScreen> onOpen;
  const _CarDisplay({required this.screen, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final phone = w < 640;
    return Semantics(
      container: true,
      label: s['dm_car'],
      child: Container(
        padding: EdgeInsets.all(phone ? 8 : 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(phone ? 20 : 30),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1C2220), Color(0xFF0A0D0C)]),
          border: Border.all(color: Brand.strokeHi),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.7), blurRadius: 60, offset: const Offset(0, 30)),
            BoxShadow(color: Brand.neon.withValues(alpha: 0.08), blurRadius: 80, spreadRadius: -20),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(phone ? 13 : 20),
          child: AspectRatio(
            aspectRatio: phone ? 4 / 3.4 : 16 / 8,
            child: Container(
              color: const Color(0xFF050807),
              child: Row(children: [
                // generic car-launcher rail
                Container(
                  width: phone ? 46 : 64,
                  decoration: const BoxDecoration(color: Color(0xFF0B100E), border: BorderDirectional(end: BorderSide(color: Brand.stroke))),
                  child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    _Clock(style: TextStyle(fontSize: phone ? 11 : 13, fontWeight: FontWeight.w700, color: Brand.text, fontFamily: 'Inter')),
                    for (final d in DemoScreen.values)
                      _RailIcon(key: ValueKey('demo-car-${d.name}'), icon: d.icon, label: s[d.key], selected: d == screen, onTap: () => onOpen(d), small: phone),
                  ]),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 380),
                    transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.98, end: 1.0).animate(a), child: c)),
                    child: KeyedSubtree(
                      key: ValueKey(screen),
                      child: Padding(
                        padding: EdgeInsets.all(phone ? 12 : 22),
                        child: switch (screen) {
                          DemoScreen.home => _HomeScreen(onOpen: onOpen),
                          DemoScreen.speed => const _SpeedScreen(),
                          DemoScreen.radio => const _RadioScreen(),
                          DemoScreen.parking => const _ParkingScreen(),
                          DemoScreen.sos => const _SosScreen(),
                          DemoScreen.clock => const _ClockScreen(),
                        },
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _RailIcon extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected, small;
  final VoidCallback onTap;
  const _RailIcon({super.key, required this.icon, required this.label, required this.selected, required this.onTap, this.small = false});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkResponse(
            onTap: onTap,
            radius: 24,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: small ? 32 : 42,
              height: small ? 32 : 42,
              decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? Brand.neon.withValues(alpha: 0.16) : Colors.transparent),
              child: Icon(icon, size: small ? 17 : 21, color: selected ? Brand.neon : Brand.text2),
            ),
          ),
        ),
      );
}

/// Live HH:mm.
class _Clock extends StatefulWidget {
  final TextStyle style;
  final bool seconds;
  const _Clock({required this.style, this.seconds = false});

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  late Timer _t;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _now = DateTime.now()));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  String _two(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) =>
      Text('${_two(_now.hour)}:${_two(_now.minute)}${widget.seconds ? ':${_two(_now.second)}' : ''}', style: widget.style, textDirection: TextDirection.ltr);
}

// ---- home

class _HomeScreen extends StatelessWidget {
  final ValueChanged<DemoScreen> onOpen;
  const _HomeScreen({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final small = MediaQuery.sizeOf(context).width < 640;
    final tiles = DemoScreen.values.where((d) => d != DemoScreen.home).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const LogoMark(size: 22),
        const SizedBox(width: 10),
        Expanded(child: Text(s['brand'], style: TextStyle(fontSize: small ? 13 : 16, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: Brand.text))),
        const Icon(Icons.wb_cloudy_rounded, size: 16, color: Brand.text2),
        const SizedBox(width: 6),
        Text(s['dm_weather'], style: TextStyle(fontSize: small ? 11 : 13, color: Brand.text2)),
      ]),
      SizedBox(height: small ? 10 : 18),
      Expanded(
        child: LayoutBuilder(builder: (_, c) {
          final cols = c.maxWidth > 520 ? 3 : 2;
          final rows = (tiles.length / cols).ceil();
          const gap = 10.0;
          final tw = (c.maxWidth - gap * (cols - 1)) / cols;
          final th = (c.maxHeight - gap * (rows - 1)) / rows;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final d in tiles)
              SizedBox(
                width: tw,
                height: th,
                child: Material(
                  color: Colors.white.withValues(alpha: 0.045),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onOpen(d),
                    child: Padding(
                      padding: EdgeInsets.all(small ? 8 : 14),
                      child: Row(children: [
                        Container(
                          width: small ? 28 : 38,
                          height: small ? 28 : 38,
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: (d == DemoScreen.sos ? Brand.amber : Brand.neon).withValues(alpha: 0.14)),
                          child: Icon(d.icon, size: small ? 16 : 20, color: d == DemoScreen.sos ? Brand.amber : Brand.neon),
                        ),
                        SizedBox(width: small ? 8 : 12),
                        Expanded(child: Text(s[d.key], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: small ? 12 : 15, fontWeight: FontWeight.w600, color: Brand.text))),
                      ]),
                    ),
                  ),
                ),
              ),
          ]);
        }),
      ),
    ]);
  }
}

// ---- speed

class _SpeedScreen extends StatelessWidget {
  const _SpeedScreen();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final small = MediaQuery.sizeOf(context).width < 640;
    return Looping(
      period: const Duration(seconds: 14),
      builder: (_, t) {
        // sample drive: accelerates past the alert speed and settles
        final speed = 60 + 72 * math.sin(t * math.pi).clamp(0.0, 1.0) * (0.85 + 0.15 * math.sin(t * 9));
        const alert = 120.0;
        final info = Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Info(label: s['dm_avg'], value: '74 km/h'),
          _Info(label: s['dm_max'], value: '131 km/h'),
          _Info(label: s['dm_trip'], value: '18.4 km'),
        ]);
        return Column(children: [
          Expanded(
            child: Row(children: [
              Expanded(flex: 3, child: CustomPaint(painter: GaugePainter(speed: speed, alertAt: alert), child: const SizedBox.expand())),
              if (!small) ...[const SizedBox(width: 12), Expanded(flex: 2, child: info)],
            ]),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(speed > alert ? Icons.warning_amber_rounded : Icons.gps_fixed_rounded, size: 14, color: speed > alert ? Brand.amber : Brand.neon),
            const SizedBox(width: 6),
            Text(speed > alert ? s['dm_alert'] : s['dm_gps'], style: TextStyle(fontSize: 12, color: speed > alert ? Brand.amber : Brand.text2)),
          ]),
        ]);
      },
    );
  }
}

class _Info extends StatelessWidget {
  final String label, value;
  const _Info({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: Colors.white.withValues(alpha: 0.04), border: Border.all(color: Brand.stroke)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 10, letterSpacing: 1.2, color: Brand.text3)),
          const SizedBox(height: 2),
          Text(value, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Brand.text, fontFamily: 'Inter')),
        ]),
      );
}

// ---- radio

class _RadioScreen extends StatefulWidget {
  const _RadioScreen();

  @override
  State<_RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<_RadioScreen> {
  static const _genres = ['Pop', 'Jazz', 'News', 'Classical', 'Arabic'];
  int _i = 0;
  bool _playing = true;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final small = MediaQuery.sizeOf(context).width < 640;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Container(
          width: small ? 48 : 72,
          height: small ? 48 : 72,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: Brand.neonGradient),
          child: Icon(Icons.radio_rounded, color: const Color(0xFF02140A), size: small ? 24 : 34),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s['dm_station']} ${_i + 1}', style: TextStyle(fontSize: small ? 15 : 20, fontWeight: FontWeight.w700, color: Brand.text)),
            const SizedBox(height: 4),
            Text('${_genres[_i]} · ${s['dm_genre']}', style: TextStyle(fontSize: small ? 11 : 13, color: Brand.text2)),
          ]),
        ),
        Pill(s['dm_live'], color: Brand.red),
      ]),
      Expanded(child: Looping(period: const Duration(seconds: 2), builder: (_, t) => CustomPaint(painter: EqualizerPainter(t, playing: _playing), child: const SizedBox.expand()))),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _RoundBtn(icon: Icons.skip_previous_rounded, label: 'Previous', onTap: () => setState(() => _i = (_i + _genres.length - 1) % _genres.length)),
        const SizedBox(width: 16),
        _RoundBtn(
          key: const ValueKey('demo-radio-play'),
          icon: _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          label: _playing ? 'Pause' : 'Play',
          big: true,
          onTap: () => setState(() => _playing = !_playing),
        ),
        const SizedBox(width: 16),
        _RoundBtn(icon: Icons.skip_next_rounded, label: 'Next', onTap: () => setState(() => _i = (_i + 1) % _genres.length)),
      ]),
    ]);
  }
}

class _RoundBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool big;
  const _RoundBtn({super.key, required this.icon, required this.label, required this.onTap, this.big = false});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: InkResponse(
          onTap: onTap,
          child: Container(
            width: big ? 52 : 42,
            height: big ? 52 : 42,
            decoration: BoxDecoration(shape: BoxShape.circle, color: big ? Brand.neon : Colors.white.withValues(alpha: 0.07)),
            child: Icon(icon, color: big ? const Color(0xFF02140A) : Brand.text, size: big ? 28 : 22),
          ),
        ),
      );
}

// ---- parking

class _ParkingScreen extends StatefulWidget {
  const _ParkingScreen();

  @override
  State<_ParkingScreen> createState() => _ParkingScreenState();
}

class _ParkingScreenState extends State<_ParkingScreen> {
  int _left = 47 * 60 + 12; // seconds (sample)
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _left = math.max(0, _left - 1)));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final small = MediaQuery.sizeOf(context).width < 640;
    final h = _left ~/ 3600, m = (_left % 3600) ~/ 60, sec = _left % 60;
    final left = '${h > 0 ? '$h:' : ''}${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(s['dm_park_saved'], style: TextStyle(fontSize: small ? 15 : 20, fontWeight: FontWeight.w700, color: Brand.text)),
      const SizedBox(height: 4),
      Text(s['dm_park_where'], style: const TextStyle(fontSize: 13, color: Brand.text2)),
      SizedBox(height: small ? 8 : 16),
      Text(s['dm_park_left'], style: const TextStyle(fontSize: 11, color: Brand.text3)),
      Text(left, textDirection: TextDirection.ltr, style: TextStyle(fontSize: small ? 22 : 30, fontWeight: FontWeight.w800, color: Brand.neon, fontFamily: 'Inter')),
      SizedBox(height: small ? 8 : 14),
      Wrap(spacing: 8, runSpacing: 8, children: [
        GhostButton(key: const ValueKey('demo-park-add'), label: s['dm_park_add'], compact: true, onTap: () => setState(() => _left += 30 * 60)),
        GhostButton(label: s['dm_park_nav'], compact: true, icon: Icons.navigation_rounded, onTap: () {}),
      ]),
    ]);
    return Row(children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(color: const Color(0xFF0B1210), child: Looping(period: const Duration(seconds: 3), builder: (_, t) => CustomPaint(painter: MapPainter(t), child: const SizedBox.expand()))),
        ),
      ),
      SizedBox(width: small ? 10 : 20),
      Expanded(child: info),
    ]);
  }
}

// ---- Car SOS (test mode)

class _SosScreen extends StatefulWidget {
  const _SosScreen();

  @override
  State<_SosScreen> createState() => _SosScreenState();
}

enum _Sos { idle, counting, done, cancelled }

class _SosScreenState extends State<_SosScreen> {
  static const _total = 20;
  _Sos _state = _Sos.idle;
  int _left = _total;
  Timer? _t;

  void _start() {
    track('demo_sos_test');
    _t?.cancel();
    setState(() {
      _state = _Sos.counting;
      _left = _total;
    });
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() {
        _left--;
        if (_left <= 0) {
          t.cancel();
          _state = _Sos.done;
        }
      });
    });
  }

  void _cancel() {
    _t?.cancel();
    setState(() => _state = _Sos.cancelled);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final small = MediaQuery.sizeOf(context).width < 640;
    if (_state == _Sos.counting) {
      return Row(children: [
        Expanded(child: CustomPaint(painter: CountdownPainter(_left / _total, label: '$_left'), child: const SizedBox.expand())),
        const SizedBox(width: 16),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s['dm_sos_count'], style: TextStyle(fontSize: small ? 13 : 17, height: 1.4, fontWeight: FontWeight.w600, color: Brand.text)),
            const SizedBox(height: 14),
            PrimaryButton(key: const ValueKey('demo-sos-cancel'), label: s['dm_sos_cancel'], compact: true, onTap: _cancel),
          ]),
        ),
      ]);
    }
    final msg = switch (_state) { _Sos.done => s['dm_sos_done'], _Sos.cancelled => s['dm_sos_cancelled'], _ => s['dm_sos_watch'] };
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(
        width: small ? 54 : 72,
        height: small ? 54 : 72,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Brand.neon.withValues(alpha: 0.12), border: Border.all(color: Brand.neon.withValues(alpha: 0.5))),
        child: Icon(Icons.shield_rounded, color: Brand.neon, size: small ? 28 : 36),
      ),
      const SizedBox(height: 12),
      Text(s['dm_sos_on'], style: TextStyle(fontSize: small ? 16 : 20, fontWeight: FontWeight.w700, color: Brand.text)),
      const SizedBox(height: 6),
      Text(msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, height: 1.4, color: Brand.text2)),
      const SizedBox(height: 14),
      GhostButton(key: const ValueKey('demo-sos-test'), label: s['dm_sos_test'], compact: true, icon: Icons.play_circle_outline_rounded, onTap: _start),
    ]);
  }
}

// ---- clock designs (drawn samples in the gallery's spirit)

class _ClockScreen extends StatefulWidget {
  const _ClockScreen();

  @override
  State<_ClockScreen> createState() => _ClockScreenState();
}

class _ClockScreenState extends State<_ClockScreen> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final small = MediaQuery.sizeOf(context).width < 640;
    final big = small ? 46.0 : 84.0;
    final designs = <Widget>[
      _Clock(style: TextStyle(fontSize: big, fontWeight: FontWeight.w300, color: Brand.text, fontFamily: 'Inter', letterSpacing: 4)),
      _Clock(style: TextStyle(fontSize: big, fontWeight: FontWeight.w800, color: Brand.neon, fontFamily: 'Inter', shadows: const [Shadow(color: Brand.neon, blurRadius: 24)])),
      const _Analog(),
      _Clock(seconds: true, style: TextStyle(fontSize: big * 0.75, fontWeight: FontWeight.w600, color: Brand.amber, fontFamily: 'Inter', letterSpacing: 2)),
    ];
    return Column(children: [
      Expanded(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: Center(key: ValueKey(_i), child: designs[_i]),
        ),
      ),
      GhostButton(key: const ValueKey('demo-clock-next'), label: s['dm_clock_next'], compact: true, icon: Icons.swap_horiz_rounded, onTap: () => setState(() => _i = (_i + 1) % designs.length)),
    ]);
  }
}

class _Analog extends StatelessWidget {
  const _Analog();

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1,
        child: Looping(period: const Duration(seconds: 1), builder: (_, _) => CustomPaint(painter: _AnalogPainter(DateTime.now()))),
      );
}

class _AnalogPainter extends CustomPainter {
  final DateTime now;
  _AnalogPainter(this.now);

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.shortestSide * 0.45;
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Brand.strokeHi);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * r * 0.84, c + Offset(math.cos(a), math.sin(a)) * r * 0.95, Paint()..color = Brand.text2..strokeWidth = 2);
    }
    void hand(double turns, double len, double width, Color col) {
      final a = turns * 2 * math.pi - math.pi / 2;
      canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * r * len, Paint()..color = col..strokeWidth = width..strokeCap = StrokeCap.round);
    }

    hand((now.hour % 12 + now.minute / 60) / 12, 0.5, 4, Brand.text);
    hand((now.minute + now.second / 60) / 60, 0.75, 3, Brand.text);
    hand(now.second / 60, 0.82, 1.5, Brand.neon);
    canvas.drawCircle(c, 4, Paint()..color = Brand.neon);
  }

  @override
  bool shouldRepaint(_AnalogPainter o) => o.now.second != now.second;
}
