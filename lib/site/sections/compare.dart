// Comparison: a basic setup vs. the integrated AFREET DRIVE experience (no competitor claims).
import 'package:flutter/material.dart';

import '../brand.dart';
import '../i18n.dart';
import '../nav.dart';
import '../widgets.dart';

class CompareSection extends StatelessWidget {
  const CompareSection({super.key});

  static const rows = 7;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final phone = w < 700;
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Reveal(child: Heading(kicker: s['cp_kicker'], title: s['cp_title'], center: true)),
        const SizedBox(height: 48),
        Reveal(
          child: Glass(
            radius: 28,
            padding: EdgeInsets.all(phone ? 14 : 28),
            child: Column(children: [
              if (!phone)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
                  child: Row(children: [
                    Expanded(child: Text(s['cp_basic'], style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.text3))),
                    const SizedBox(width: 24),
                    Expanded(child: Row(children: [const LogoMark(size: 18), const SizedBox(width: 8), Text(s['cp_afreet'], style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Brand.neon))])),
                  ]),
                ),
              for (var i = 1; i <= rows; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: Brand.stroke))),
                  child: phone
                      ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _Cell(text: s['cp_${i}_a'], good: false),
                          const SizedBox(height: 8),
                          _Cell(text: s['cp_${i}_b'], good: true),
                        ])
                      : Row(children: [
                          Expanded(child: _Cell(text: s['cp_${i}_a'], good: false)),
                          const SizedBox(width: 24),
                          Expanded(child: _Cell(text: s['cp_${i}_b'], good: true)),
                        ]),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 32),
        Center(child: PrimaryButton(label: s['cta_premium'], icon: Icons.lock_open_rounded, onTap: () => unlockPremium(context, 'compare'))),
      ]),
    );
  }
}

class _Cell extends StatelessWidget {
  final String text;
  final bool good;
  const _Cell({required this.text, required this.good});

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(good ? Icons.check_circle_rounded : Icons.remove_circle_outline_rounded, size: 19, color: good ? Brand.neon : Brand.text3),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(fontSize: 15, height: 1.45, color: good ? Brand.text : Brand.text3, fontWeight: good ? FontWeight.w600 : FontWeight.w400))),
      ]);
}
