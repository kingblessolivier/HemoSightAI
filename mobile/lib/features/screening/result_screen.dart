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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.verified_user_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(context.t('saved_deleted'))),
              ],
            ),
          ),
        );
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
    void finish() => Navigator.popUntil(context, (r) => r.isFirst);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) finish();
      },
      child: BrandPage(
        title: context.t('new_screening'),
        color: refer ? C.refer : C.ok,
        leading: IconButton(tooltip: context.t('close'), onPressed: finish, icon: const Icon(Icons.close_rounded)),
        header: Semantics(
          liveRegion: true,
          child: Column(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.4, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                                      ),
                  child: Icon(refer ? Icons.bloodtype_outlined : Icons.check_rounded, color: refer ? C.refer : C.ok, size: 44),
                ),
              ),
              const SizedBox(height: S.lg),
              Text(
                context.t(refer ? 'result_refer_title' : 'result_ok_title'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1.2),
              ),
              const SizedBox(height: S.xl),
              Row(
                children: [
                  Text(
                    context.t('confidence'),
                    style: const TextStyle(color: C.onDark2, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const Spacer(),
                  Text(
                    context.t(confKey),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: S.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: (conf - 0.5) * 2),
                  duration: const Duration(milliseconds: 900),
                  curve: M.curve,
                  builder: (_, v, _) =>
                      LinearProgressIndicator(value: v, minHeight: 10, color: Colors.white, backgroundColor: Colors.white.withValues(alpha: 0.22)),
                ),
              ),
            ],
          ),
        ),
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (refer) ...[
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: C.refer),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReferralSlipScreen(screening: s))),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.receipt_long_outlined, size: 22),
                    const SizedBox(width: S.sm),
                    Text(context.t('show_slip')),
                  ],
                ),
              ),
              const SizedBox(height: S.sm),
              OutlinedButton(onPressed: finish, child: Text(context.t('finish'))),
            ] else
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: C.ok),
                onPressed: finish,
                child: Text(context.t('finish')),
              ),
          ],
        ),
        children: [
          Reveal(child: Panel(padding: EdgeInsets.zero, child: ChildRow(s: s, trailing: const SizedBox.shrink()))),
          const SizedBox(height: S.md),
          Reveal(
            index: 1,
            child: Panel(
              child: Row(
                children: [
                  IconBadge(refer ? Icons.local_hospital_outlined : Icons.verified_outlined, color: refer ? C.refer : C.ok, bg: refer ? C.referBg : C.okBg),
                  const SizedBox(width: S.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('next_steps'), style: tt.labelMedium),
                        const SizedBox(height: 2),
                        Text(context.t(refer ? 'advice_refer' : 'advice_ok'), style: tt.titleMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: S.md),
          Reveal(
            index: 2,
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const IconBadge(Icons.record_voice_over_outlined, size: 40),
                      const SizedBox(width: S.md),
                      Expanded(child: Text(context.t('tell_caregiver'), style: tt.titleSmall)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: C.brandSoft, borderRadius: BorderRadius.circular(40)),
                        child: const Text(
                          'RW',
                          style: TextStyle(color: C.brand, fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: S.md),
                  // Caregivers are addressed in Kinyarwanda.
                  Text(app.t(refer ? 'say_refer' : 'say_ok', lang: 'rw'), style: tt.bodyLarge),
                ],
              ),
            ),
          ),
          const SizedBox(height: S.md),
          Reveal(
            index: 3,
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: Panel(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  shape: const Border(),
                  tilePadding: const EdgeInsets.symmetric(horizontal: S.xl),
                  leading: const Icon(Icons.tune_rounded, color: C.muted),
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
          ),
          const SizedBox(height: S.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.info_rounded, size: 16, color: C.muted),
              const SizedBox(width: S.xs),
              Flexible(
                child: Text(context.t('note_screening'), style: tt.bodySmall, textAlign: TextAlign.center),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(k, style: Theme.of(context).textTheme.bodyMedium)),
        Text(v, style: Theme.of(context).textTheme.titleSmall),
      ],
    ),
  );
}
