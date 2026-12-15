import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import 'referral_slip_screen.dart';

/// 0.5-1.0: how far the score is from the threshold (same rule as the Django API).
double confidenceOf(double p, double t) => p >= t ? 0.5 + 0.5 * (p - t) / (1 - t) : 0.5 + 0.5 * (t - p) / t;

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.screening, this.elapsedMs});
  final Screening screening;
  final int? elapsedMs;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.elapsedMs != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            const Icon(Icons.verified_user_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(context.t('saved_deleted'))),
          ]),
        ));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.screening;
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final refer = s.referred;
    final conf = confidenceOf(s.probability, s.threshold);
    final confKey = conf >= 0.8 ? 'conf_high' : (conf >= 0.65 ? 'conf_medium' : 'conf_low');
    final fg = refer ? C.refer : C.ok, bg = refer ? C.referBg : C.okBg;
    void finish() => Navigator.popUntil(context, (r) => r.isFirst);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) finish();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(context.t('new_screening')),
          actions: [IconButton(tooltip: context.t('close'), onPressed: finish, icon: const Icon(Icons.close_rounded))],
        ),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(S.xl, S.sm, S.xl, S.xl), children: [
                Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.all(S.xxl),
                    decoration: BoxDecoration(color: bg, borderRadius: R.heroR, border: Border.all(color: fg.withValues(alpha: 0.25))),
                    child: Column(children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(color: fg, shape: BoxShape.circle, boxShadow: [
                          BoxShadow(color: fg.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10)),
                        ]),
                        child: Icon(refer ? Icons.bloodtype_rounded : Icons.check_rounded, color: Colors.white, size: 40),
                      ),
                      const SizedBox(height: S.lg),
                      Text(context.t(refer ? 'result_refer_title' : 'result_ok_title'),
                          style: tt.headlineSmall?.copyWith(color: fg), textAlign: TextAlign.center),
                      const SizedBox(height: S.xs),
                      Text(context.t(refer ? 'result_refer_sub' : 'result_ok_sub'), style: tt.bodyMedium?.copyWith(color: C.ink)),
                      const SizedBox(height: S.xl),
                      Row(children: [
                        Text(context.t('confidence'), style: tt.labelMedium),
                        const Spacer(),
                        Text(context.t(confKey), style: tt.labelMedium?.copyWith(color: C.ink)),
                      ]),
                      const SizedBox(height: S.sm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: (conf - 0.5) * 2),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 10, color: fg, backgroundColor: C.surface),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: S.lg),
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const IconBadge(Icons.checklist_rounded, size: 36),
                      const SizedBox(width: S.md),
                      Text(context.t('next_steps'), style: tt.titleMedium),
                    ]),
                    const SizedBox(height: S.md),
                    Text(context.t(refer ? 'advice_refer' : 'advice_ok'), style: tt.bodyLarge),
                    const SizedBox(height: S.sm),
                    Text(app.t(refer ? 'advice_refer' : 'advice_ok', lang: app.otherLang),
                        style: tt.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
                  ]),
                ),
                const SizedBox(height: S.lg),
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const IconBadge(Icons.record_voice_over_rounded, color: C.warn, bg: C.warnBg, size: 36),
                      const SizedBox(width: S.md),
                      Text(context.t('tell_caregiver'), style: tt.titleMedium),
                    ]),
                    const SizedBox(height: S.md),
                    // Caregivers are addressed in Kinyarwanda first.
                    Text(app.t(refer ? 'say_refer' : 'say_ok', lang: 'rw'), style: tt.bodyLarge),
                    if (app.lang != 'rw') ...[
                      const SizedBox(height: S.sm),
                      Text(app.t(refer ? 'say_refer' : 'say_ok', lang: 'en'), style: tt.bodyMedium),
                    ],
                  ]),
                ),
                const SizedBox(height: S.lg),
                Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: Panel(
                    padding: EdgeInsets.zero,
                    child: ExpansionTile(
                      shape: const Border(),
                      tilePadding: const EdgeInsets.symmetric(horizontal: S.xl),
                      title: Text(context.t('details'), style: tt.titleSmall),
                      childrenPadding: const EdgeInsets.fromLTRB(S.xl, 0, S.xl, S.lg),
                      children: [
                        _kv(context, context.t('probability'), s.probability.toStringAsFixed(3)),
                        _kv(context, context.t('threshold'), s.threshold.toStringAsFixed(3)),
                        _kv(context, context.t('model_in_use'), s.modelVersion),
                        if (widget.elapsedMs != null) _kv(context, 'Time', '${widget.elapsedMs} ms'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: S.lg),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: C.muted),
                  const SizedBox(width: S.sm),
                  Expanded(child: Text(context.t('note_screening'), style: tt.bodySmall)),
                ]),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(S.xl, S.sm, S.xl, S.lg),
              child: Column(children: [
                if (refer) ...[
                  FilledButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReferralSlipScreen(screening: s))),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.receipt_long_rounded, size: 20),
                      const SizedBox(width: S.sm),
                      Text(context.t('show_slip')),
                    ]),
                  ),
                  const SizedBox(height: S.sm),
                  OutlinedButton(onPressed: finish, child: Text(context.t('finish'))),
                ] else
                  FilledButton(onPressed: finish, child: Text(context.t('finish'))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: Theme.of(context).textTheme.bodyMedium)),
          Text(v, style: Theme.of(context).textTheme.titleSmall),
        ]),
      );
}
