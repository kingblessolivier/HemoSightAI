import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/export/export.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';

/// Referral slip for the caregiver. It opens in the app's language; the worker can switch
/// the slip alone to the caregiver's language, then share or print it as a PDF (D29).
class ReferralSlipScreen extends StatefulWidget {
  const ReferralSlipScreen({super.key, required this.screening});
  final Screening screening;

  @override
  State<ReferralSlipScreen> createState() => _ReferralSlipScreenState();
}

class _ReferralSlipScreenState extends State<ReferralSlipScreen> {
  String? _lang; // null: follow the app language
  bool _sharing = false;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final lang = _lang ?? app.lang;
    String t(String k, {Map<String, Object>? args}) => app.t(k, lang: lang, args: args);
    String date(DateTime d) => fmtDateIn(lang, d);
    final tt = Theme.of(context).textTheme;
    final s = widget.screening;
    final hasName = s.childName?.isNotEmpty ?? false;

    Future<void> share() async {
      setState(() => _sharing = true);
      try {
        await shareReferralSlip(s, tr: t, date: date);
      } finally {
        if (mounted) setState(() => _sharing = false);
      }
    }

    return BrandPage(
      title: context.t('slip_title'),
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        FilledButton.icon(
          onPressed: _sharing ? null : share,
          icon: _sharing
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : const Icon(Icons.ios_share_rounded),
          label: Text(context.t('share_slip')),
        ),
        const SizedBox(height: S.sm),
        OutlinedButton(onPressed: () => Navigator.popUntil(context, (r) => r.isFirst), child: Text(context.t('finish'))),
      ]),
      children: [
        Reveal(
          child: Row(children: [
            Expanded(child: Text(context.t('slip_lang'), style: tt.titleSmall)),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'rw', label: Text('Kinyarwanda')),
              ],
              selected: {lang},
              onSelectionChanged: (v) => setState(() => _lang = v.first),
            ),
          ]),
        ),
        const SizedBox(height: S.lg),
        Reveal(
          index: 1,
          child: AnimatedSwitcher(
            duration: M.med,
            child: Panel(
              key: ValueKey(lang),
              padding: EdgeInsets.zero,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(S.xl, S.lg, S.xl, S.lg),
                  color: C.brandDeep,
                  child: Row(children: [
                    const Logo(size: 40, tile: false),
                    const SizedBox(width: S.md),
                    Expanded(
                      child: Text(t('slip_title'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.all(S.xl),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: C.referBg, borderRadius: BorderRadius.circular(40)),
                      child: Text(t('slip_reason_text'), style: const TextStyle(color: C.refer, fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                    const SizedBox(height: S.md),
                    Text(hasName ? s.childName! : (s.childCode ?? t('slip_no_code')),
                        style: const TextStyle(color: C.ink, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                    if (hasName && (s.childCode?.isNotEmpty ?? false))
                      Text('${t('slip_code')}: ${s.childCode}', style: tt.titleSmall?.copyWith(color: C.text2, letterSpacing: 0.5)),
                    const SizedBox(height: 4),
                    Text(
                      [
                        t('months_short', args: {'n': s.ageMonths}),
                        t(s.sex == 'F' ? 'girl' : 'boy'),
                        s.village,
                        if (s.isibo?.isNotEmpty ?? false) s.isibo!,
                      ].join(' · '),
                      style: tt.bodySmall,
                    ),
                    const SizedBox(height: S.xl),
                    Row(children: [
                      Expanded(child: _Field(label: t('slip_screened_on'), value: date(s.createdAt))),
                      const SizedBox(width: S.sm),
                      Expanded(child: _Field(label: t('slip_go_before'), value: date(s.dueBy), alert: true)),
                    ]),
                    if (s.healthCentre?.isNotEmpty ?? false) ...[
                      const SizedBox(height: S.sm),
                      SizedBox(width: double.infinity, child: _Field(label: t('health_centre'), value: s.healthCentre!)),
                    ],
                    const SizedBox(height: S.lg),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(S.lg),
                      decoration: BoxDecoration(color: C.brandSoft, borderRadius: R.controlR),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t('slip_body'), style: tt.titleMedium?.copyWith(color: C.brandDeep)),
                        const SizedBox(height: S.xs),
                        Text(t('slip_bring'), style: tt.bodyMedium),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, this.alert = false});
  final String label, value;
  final bool alert;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(S.md, S.md, S.md, S.md),
        decoration: BoxDecoration(color: alert ? C.referBg : C.bg, borderRadius: R.controlR),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label.toUpperCase(), style: TextStyle(color: alert ? C.refer : C.text2, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(color: alert ? C.refer : C.ink, fontSize: 18, fontWeight: FontWeight.w800)),
        ]),
      );
}
