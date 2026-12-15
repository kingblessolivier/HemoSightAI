import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/pipeline/analyzer.dart';
import '../../core/pipeline/image_ops.dart';
import '../../core/pipeline/pipeline.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import 'child_form_screen.dart';
import 'result_screen.dart';

/// Runs the pipeline and the model, then saves the record and shows the result.
/// Pops with the list of problems if the photo must be retaken.
class AnalysingScreen extends StatefulWidget {
  const AnalysingScreen({super.key, required this.draft, required this.photo, required this.box});
  final ScreeningDraft draft;
  final Rgb photo;
  final Box box;

  @override
  State<AnalysingScreen> createState() => _AnalysingScreenState();
}

class _AnalysingScreenState extends State<AnalysingScreen> {
  int _step = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    final app = context.app;
    final sw = Stopwatch()..start();
    final res = await analyse(widget.photo, widget.box);
    if (!mounted) return;
    setState(() => _step = 1);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!res.ok) {
      await app.db.addQualityEvent(res.problems);
      widget.draft.retakes++;
      if (mounted) Navigator.pop(context, res.problems);
      return;
    }
    setState(() => _step = 2);
    final prob = await app.classifier.predict(res.input!);
    final elapsed = sw.elapsedMilliseconds;
    final t = app.meta.threshold;
    final s = Screening(
      id: AppState.newId(),
      createdAt: DateTime.now(),
      childCode: widget.draft.childCode,
      ageMonths: widget.draft.ageMonths,
      sex: widget.draft.sex,
      village: widget.draft.village,
      label: prob >= t ? Label.anemic : Label.notAnemic,
      probability: prob,
      threshold: t,
      modelVersion: app.meta.name,
      retakes: widget.draft.retakes,
      referralStatus: prob >= t ? Referral.pending : Referral.notNeeded,
    );
    await app.db.insert(s);
    app.changed();
    if (sw.elapsedMilliseconds < 1200) await Future<void>.delayed(Duration(milliseconds: 1200 - sw.elapsedMilliseconds));
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ResultScreen(screening: s, elapsedMs: elapsed)));
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final steps = ['step_quality', 'step_find', 'step_model'];
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(S.xxl),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const _Pulse(),
              const SizedBox(height: S.xxxl),
              Text(context.t('analysing'), style: tt.headlineSmall),
              const SizedBox(height: S.xxl),
              Panel(
                child: Column(children: [
                  for (final (i, k) in steps.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: S.sm),
                      child: Row(children: [
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: i < _step
                              ? const Icon(Icons.check_circle_rounded, color: C.ok)
                              : i == _step
                                  ? const Padding(padding: EdgeInsets.all(4), child: CircularProgressIndicator(strokeWidth: 2.5))
                                  : const Icon(Icons.radio_button_unchecked_rounded, color: C.line),
                        ),
                        const SizedBox(width: S.md),
                        Expanded(
                          child: Text(context.t(k),
                              style: tt.titleSmall?.copyWith(color: i <= _step ? C.ink : C.muted, fontWeight: i == _step ? FontWeight.w800 : FontWeight.w600)),
                        ),
                      ]),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse();

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      height: 160,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Stack(alignment: Alignment.center, children: [
          for (final o in [0.0, 0.5])
            Builder(builder: (_) {
              final t = (_c.value + o) % 1.0;
              return Container(
                width: 80 + 80 * t,
                height: 80 + 80 * t,
                decoration: BoxDecoration(shape: BoxShape.circle, color: C.brand.withValues(alpha: 0.18 * (1 - t))),
              );
            }),
          const Logo(size: 80),
        ]),
      ),
    );
  }
}
