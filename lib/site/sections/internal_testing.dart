// "Internal Testing": a separate sign-up next to Early Access (Closed Testing), with live capacity.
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
    if (!internalTestingClient.configured) return const SizedBox.shrink();
    final s = S.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final cap = _cap;
    final full = cap != null && cap.closed;
    final rotatingFull = cap != null && cap.available <= 0 && cap.rotating;

    final slots = cap == null
        ? const SizedBox.shrink()
        : Column(key: const ValueKey('it-capacity'), crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              full
                  ? s['it_full_short']
                  : rotatingFull
                      ? s['it_rotating']
                      : s['it_slots'].replaceAll('{n}', '${cap.available}').replaceAll('{max}', '${cap.capacity}'),
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: full ? Brand.amber : Brand.neon),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: cap.capacity == 0 ? 1 : (cap.capacity - cap.available) / cap.capacity,
                minHeight: 6,
                color: full ? Brand.amber : Brand.neon,
                backgroundColor: Brand.stroke,
              ),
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
        labelText: s['it_label'],
        helperText: s['it_hint'],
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

    final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Kicker(s['it_kicker']),
      const SizedBox(height: 14),
      Text(s['it_title'], style: TextStyle(fontSize: w < 640 ? 26 : 34, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -0.8, color: Brand.text)),
      const SizedBox(height: 12),
      Text(s['it_sub'].replaceAll('{days}', '${cap?.expiryDays ?? 30}'), style: const TextStyle(fontSize: 15.5, height: 1.6, color: Brand.text2)),
      const SizedBox(height: 14),
      Text(s['it_optin_note'], style: const TextStyle(fontSize: 13.5, height: 1.5, color: Brand.text3)),
    ]);

    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      slots,
      if (cap != null) const SizedBox(height: 18),
      field,
      const SizedBox(height: 14),
      PrimaryButton(
        key: const ValueKey('it-submit'),
        label: full ? s['it_full_short'] : (_busy ? s['it_loading'] : s['it_btn']),
        icon: _busy ? Icons.hourglass_top_rounded : Icons.science_rounded,
        expand: true,
        onTap: full ? () {} : _submit,
      ),
      if (_outcome != null) Padding(padding: const EdgeInsets.only(top: 14), child: _ItResult(outcome: _outcome!)),
    ]);

    return Section(
      child: Reveal(
        child: Glass(
          radius: 28,
          border: Brand.strokeHi,
          padding: EdgeInsets.all(w < 640 ? 22 : 40),
          child: w >= 960
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: copy), const SizedBox(width: 48), Expanded(child: form)])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [copy, const SizedBox(height: 20), form]),
        ),
      ),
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
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: c.withValues(alpha: 0.08), border: Border.all(color: c.withValues(alpha: 0.4))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(outcome == InternalTestingOutcome.invitationSent ? Icons.mark_email_read_rounded : (ok ? Icons.schedule_send_rounded : Icons.error_outline_rounded), color: c, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(s[key], style: const TextStyle(fontSize: 14.5, height: 1.45, fontWeight: FontWeight.w600, color: Brand.text))),
        ]),
      ),
    );
  }
}
