// "Get AFREET DRIVE" via Internal Testing: the page's sign-up form. Same copy and design as the Early Access
// (Closed Testing) section, which is hidden (see showClosedTesting in main.dart).
// Backend: lib/internal_testing/ -> request-internal-testing (Supabase) -> GitHub Actions worker.
// The customer still has to accept the Google Play opt-in invitation before installing.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../early_access/early_access_client.dart' show isValidEmail;
import '../../internal_testing/internal_testing_client.dart';
import '../analytics.dart';
import '../brand.dart';
import '../i18n.dart';
import '../nav.dart';
import '../widgets.dart';

class InternalTestingSection extends StatefulWidget {
  const InternalTestingSection({super.key});

  /// How often, and for how long, the page asks whether the invitation email has been sent
  /// (90 x 20 s = 30 minutes, i.e. also covers the scheduled fallback).
  static Duration pollEvery = const Duration(seconds: 20);
  static int maxPolls = 90;

  @override
  State<InternalTestingSection> createState() => _InternalTestingSectionState();
}

class _InternalTestingSectionState extends State<InternalTestingSection> {
  final _email = TextEditingController();
  bool _busy = false;
  bool _invalid = false;
  InternalTestingOutcome? _outcome;
  InternalTestingCapacity? _cap;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    internalTestingClient.capacity().then((c) {
      if (mounted) setState(() => _cap = c);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!isValidEmail(_email.text)) {
      setState(() {
        _invalid = true;
        _outcome = null;
      });
      return;
    }
    final lang = S.of(context).lang;
    _stopPolling();
    setState(() {
      _busy = true;
      _invalid = false;
      _outcome = null;
    });
    track('internal_testing_submit');
    final r = await internalTestingClient.submit(email: _email.text, locale: lang);
    track('internal_testing_result', {'outcome': r.name});
    final accepted = r == InternalTestingOutcome.queued || r == InternalTestingOutcome.queuedScheduled;
    final cap = accepted || r == InternalTestingOutcome.full ? await internalTestingClient.capacity() : _cap;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _cap = cap ?? _cap;
      if (r == InternalTestingOutcome.invalidEmail) {
        _invalid = true;
      } else {
        _outcome = r;
      }
    });
    final ticket = internalTestingClient.lastTicket;
    if (accepted && ticket != null) _startPolling(ticket);
  }

  /// Follows the request until the worker reports the invitation email as sent. Never assumes it.
  void _startPolling(String ticket) {
    var n = 0;
    var inFlight = false;
    _poll = Timer.periodic(InternalTestingSection.pollEvery, (t) async {
      if (inFlight) return;
      if (++n > InternalTestingSection.maxPolls) return t.cancel();
      inFlight = true;
      final sent = await internalTestingClient.invitationSent(ticket);
      inFlight = false;
      if (!mounted || !t.isActive || !sent) return;
      t.cancel();
      track('internal_testing_invitation_sent');
      setState(() => _outcome = InternalTestingOutcome.invitationSent);
    });
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    // Built without --dart-define-from-file=.env: no sign-up endpoint. Keep the section (every
    // "Get AFREET DRIVE" button lands here) and send people to WhatsApp instead of showing nothing.
    if (!internalTestingClient.configured) {
      return Section(
        maxWidth: 760,
        child: Reveal(
          child: Glass(
            key: const ValueKey('it-unconfigured'),
            padding: const EdgeInsets.all(28),
            child: Column(children: [
              Heading(kicker: s['ea_kicker'], title: s['it_title'], center: true),
              const SizedBox(height: 16),
              Text(s['it_unavailable'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.6, color: Brand.text2)),
              const SizedBox(height: 22),
              PrimaryButton(label: s['sp_wa_btn'], icon: Icons.chat_rounded, onTap: () => openWhatsApp(context, 'internal_unconfigured')),
            ]),
          ),
        ),
      );
    }
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 960;
    final full = _cap != null && _cap!.closed; // only when the list is full AND rotation is off

    // Same copy and layout as the Early Access (Closed Testing) section, which is hidden on the page.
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

    OutlineInputBorder b(Color c, [double width = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: width));
    final field = TextField(
      key: const ValueKey('it-email'),
      controller: _email,
      enabled: !full,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      textInputAction: TextInputAction.send,
      autocorrect: false,
      enableSuggestions: false,
      inputFormatters: [LengthLimitingTextInputFormatter(254)],
      textDirection: TextDirection.ltr,
      style: const TextStyle(color: Brand.text, fontSize: 16, fontFamily: 'Inter'),
      cursorColor: Brand.neon,
      onChanged: (_) {
        if (_invalid || _outcome != null) {
          _stopPolling();
          setState(() {
            _invalid = false;
            _outcome = null;
          });
        }
      },
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: s['ea_label'],
        helperText: s['ea_hint'],
        helperMaxLines: 2,
        errorText: _invalid ? s['ea_invalid'] : null,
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
        disabledBorder: b(Brand.stroke),
      ),
    );

    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      field,
      const SizedBox(height: 16),
      Semantics(
        enabled: !_busy && !full,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: _busy ? 0.75 : 1,
          child: PrimaryButton(
            key: const ValueKey('it-submit'),
            label: full ? s['it_full_short'] : (_busy ? s['ea_loading'] : s['ea_btn']),
            icon: _busy ? Icons.hourglass_top_rounded : Icons.arrow_forward_rounded,
            expand: true,
            onTap: full ? () {} : _submit,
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
        child: _outcome == null ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(top: 16), child: _ItResult(outcome: _outcome!)),
      ),
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.lock_outline_rounded, size: 15, color: Brand.text3)),
        const SizedBox(width: 8),
        Expanded(child: Text(s['ea_privacy'], style: const TextStyle(fontSize: 12.5, height: 1.5, color: Brand.text3))),
      ]),
      const SizedBox(height: 18),
      Wrap(spacing: 10, runSpacing: 10, children: [
        GhostButton(label: s['ea_whatsapp'], icon: Icons.chat_rounded, compact: true, onTap: () => openWhatsApp(context, 'internal')),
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

class _ItResult extends StatelessWidget {
  final InternalTestingOutcome outcome;
  const _ItResult({required this.outcome});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final (ok, key) = switch (outcome) {
      InternalTestingOutcome.queued => (true, 'it_queued'),
      InternalTestingOutcome.queuedScheduled => (true, 'it_queued_scheduled'),
      InternalTestingOutcome.invitationSent => (true, 'it_sent'),
      InternalTestingOutcome.alreadyRegistered => (true, 'it_duplicate'),
      InternalTestingOutcome.full => (false, 'it_full'),
      InternalTestingOutcome.captchaFailed => (false, 'ea_captcha'),
      InternalTestingOutcome.rateLimited => (false, 'ea_rate'),
      InternalTestingOutcome.unavailable => (false, 'it_unavailable'),
      InternalTestingOutcome.invalidEmail => (false, 'ea_invalid'),
      InternalTestingOutcome.error => (false, 'ea_error'),
    };
    final c = ok ? Brand.neon : Brand.amber;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: ValueKey('it-result-${outcome.name}'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: c.withValues(alpha: 0.08), border: Border.all(color: c.withValues(alpha: 0.4))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(outcome == InternalTestingOutcome.invitationSent ? Icons.mark_email_read_rounded : (ok ? Icons.schedule_send_rounded : Icons.error_outline_rounded), color: c, size: 22),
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
