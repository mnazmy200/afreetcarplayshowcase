// "Get AFREET DRIVE": Early Access enrolment (the real install path - Google Play closed testing).
// Backend: lib/early_access/ (Supabase function + Cloudflare Turnstile).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../early_access/early_access_client.dart';
import '../../open_url.dart';
import '../analytics.dart';
import '../brand.dart';
import '../i18n.dart';
import '../nav.dart';
import '../widgets.dart';

class GetSection extends StatefulWidget {
  const GetSection({super.key});

  @override
  State<GetSection> createState() => _GetSectionState();
}

class _GetSectionState extends State<GetSection> {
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
    track('early_access_submit');
    final r = await earlyAccessClient.submit(email: _email.text, locale: lang);
    track('early_access_result', {'outcome': r.name});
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
      Kicker(s['ea_kicker']),
      const SizedBox(height: 16),
      Text(s['ea_title'], style: TextStyle(fontSize: w < 640 ? 32 : 46, height: 1.1, fontWeight: FontWeight.w800, letterSpacing: -1.2, color: Brand.text)),
      const SizedBox(height: 14),
      Text(s['ea_sub'], style: const TextStyle(fontSize: 16.5, height: 1.6, color: Brand.text2)),
      const SizedBox(height: 28),
      Text(s['ea_steps'], style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: Brand.text3)),
      const SizedBox(height: 14),
      for (final (i, k) in ['ea_s1', 'ea_s2', 'ea_s3'].indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Brand.neon.withValues(alpha: 0.12), border: Border.all(color: Brand.neon.withValues(alpha: 0.5))),
              child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Brand.neon)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(s[k], style: const TextStyle(fontSize: 15, height: 1.45, color: Brand.text))),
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
        enabled: !_busy,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: _busy ? 0.75 : 1,
          child: PrimaryButton(
            key: const ValueKey('ea-submit'),
            label: _busy ? s['ea_loading'] : s['ea_btn'],
            icon: _busy ? Icons.hourglass_top_rounded : Icons.arrow_forward_rounded,
            expand: true,
            onTap: _submit,
          ),
        ),
      ),
      if (_busy) ...[
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(99), child: const LinearProgressIndicator(minHeight: 3, color: Brand.neon, backgroundColor: Brand.stroke)),
      ],
      AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        child: _outcome == null ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(top: 16), child: _Result(outcome: _outcome!)),
      ),
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.lock_outline_rounded, size: 15, color: Brand.text3)),
        const SizedBox(width: 8),
        Expanded(child: Text(s['ea_privacy'], style: const TextStyle(fontSize: 12.5, height: 1.5, color: Brand.text3))),
      ]),
      const SizedBox(height: 18),
      Wrap(spacing: 10, runSpacing: 10, children: [
        GhostButton(
          key: const ValueKey('ea-play'),
          label: s['ea_play'],
          icon: Icons.shop_rounded,
          compact: true,
          onTap: () {
            track('play_testing_click');
            openExternalUrl(Links.playTesting);
          },
        ),
        GhostButton(label: s['ea_whatsapp'], icon: Icons.chat_rounded, compact: true, onTap: () => openWhatsApp(context, 'get')),
      ]),
    ]);

    return Section(
      child: Stack(clipBehavior: Clip.none, children: [
        const PositionedDirectional(start: -120, top: -80, child: Glow(size: 520, opacity: 0.12)),
        Reveal(
          child: Glass(
            radius: 34,
            glow: Brand.neon,
            border: Brand.neon.withValues(alpha: 0.25),
            padding: EdgeInsets.all(w < 640 ? 22 : 48),
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: copy), const SizedBox(width: 56), Expanded(child: form)])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [copy, const SizedBox(height: 22), form]),
          ),
        ),
      ]),
    );
  }
}

class _EmailField extends StatelessWidget {
  final TextEditingController controller;
  final String label, helper;
  final String? error;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;
  const _EmailField({required this.controller, required this.label, required this.helper, required this.error, required this.onChanged, required this.onSubmit});

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: w));
    return TextField(
      controller: controller,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      textInputAction: TextInputAction.send,
      autocorrect: false,
      enableSuggestions: false,
      inputFormatters: [LengthLimitingTextInputFormatter(254)],
      textDirection: TextDirection.ltr,
      style: const TextStyle(color: Brand.text, fontSize: 16, fontFamily: 'Inter'),
      cursorColor: Brand.neon,
      onChanged: onChanged,
      onSubmitted: (_) => onSubmit(),
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 2,
        errorText: error,
        prefixIcon: const Icon(Icons.alternate_email_rounded, color: Brand.text3),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        labelStyle: const TextStyle(color: Brand.text2),
        floatingLabelStyle: const TextStyle(color: Brand.neon),
        helperStyle: const TextStyle(color: Brand.text3, fontSize: 12.5),
        errorStyle: const TextStyle(color: Brand.red),
        enabledBorder: b(Brand.strokeHi),
        focusedBorder: b(Brand.neon, 1.5),
        errorBorder: b(Brand.red),
        focusedErrorBorder: b(Brand.red, 1.5),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  final EarlyAccessOutcome outcome;
  const _Result({required this.outcome});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final (ok, key) = switch (outcome) {
      EarlyAccessOutcome.invited => (true, 'ea_success'),
      EarlyAccessOutcome.alreadyRegistered => (true, 'ea_duplicate'),
      EarlyAccessOutcome.captchaFailed => (false, 'ea_captcha'),
      EarlyAccessOutcome.rateLimited => (false, 'ea_rate'),
      EarlyAccessOutcome.unavailable => (false, 'ea_unavailable'),
      EarlyAccessOutcome.invalidEmail => (false, 'ea_invalid'),
      EarlyAccessOutcome.error => (false, 'ea_error'),
    };
    final c = ok ? Brand.neon : Brand.amber;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: ValueKey('ea-result-${outcome.name}'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: c.withValues(alpha: 0.08), border: Border.all(color: c.withValues(alpha: 0.4))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(ok ? Icons.mark_email_read_rounded : Icons.error_outline_rounded, color: c, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s[key], style: const TextStyle(fontSize: 15, height: 1.45, fontWeight: FontWeight.w600, color: Brand.text)),
              if (ok) ...[const SizedBox(height: 6), Text(s['ea_spam'], style: const TextStyle(fontSize: 13, color: Brand.text2))],
            ]),
          ),
        ]),
      ),
    );
  }
}
