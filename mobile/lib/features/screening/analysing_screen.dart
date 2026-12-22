import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  const AnalysingScreen({super.key, required this.draft, required this.photo, this.box, this.eyelid});
  final ScreeningDraft draft;
  final Rgb photo;
  final Box? box;
  final Uint8List? eyelid; // mask from the confirm screen (no box)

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
    setState(() => _step = 1);
    final res = await analyse(widget.photo, widget.box, app.finder, eyelid: widget.eyelid);
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!res.ok) {
      await app.db.addQualityEvent(res.problems);
      widget.draft.retakes++;
      if (mounted) Navigator.pop(context, res.problems);
      return;
    }
    setState(() => _step = 2);
    final prob = await app.classifier.predictChild(res.input!, res.features!, widget.draft.ageMonths, widget.draft.sex);
    final elapsed = sw.elapsedMilliseconds;
    final t = app.meta.threshold;
    final s = Screening(
      id: AppState.newId(),
      createdAt: DateTime.now(),
      childCode: widget.draft.childCode,
      childName: widget.draft.childName,
      isibo: widget.draft.isibo,
      location: widget.draft.location,
      caregiverPhone: widget.draft.caregiverPhone,
      healthCentre: widget.draft.healthCentre,
      risks: widget.draft.risks,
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
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ResultScreen(screening: s, elapsedMs: elapsed, eyelid: res.input),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final steps = ['step_quality', 'step_find', 'step_model'];
    return PopScope(
      canPop: false,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          body: BrandBackground(
            curved: false,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(S.xxl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const _Pulse(),
                    const SizedBox(height: S.xxxl),
                    Text(
                      context.t('analysing'),
                      style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                    ),
                    const SizedBox(height: S.xxl),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: S.xl, vertical: S.md),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: R.cardR,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                      ),
                      child: Column(
                        children: [
                          for (final (i, k) in steps.indexed)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: S.sm),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: AnimatedSwitcher(
                                      duration: M.med,
                                      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                                      child: i < _step
                                          ? const Icon(Icons.check_circle_rounded, color: Colors.white, key: ValueKey('done'))
                                          : i == _step
                                          ? const Padding(
                                              key: ValueKey('run'),
                                              padding: EdgeInsets.all(4),
                                              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                                            )
                                          : const Icon(Icons.radio_button_unchecked_rounded, color: Colors.white38, key: ValueKey('wait')),
                                    ),
                                  ),
                                  const SizedBox(width: S.md),
                                  Expanded(
                                    child: AnimatedDefaultTextStyle(
                                      duration: M.med,
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 15,
                                        color: i <= _step ? Colors.white : Colors.white54,
                                        fontWeight: i == _step ? FontWeight.w800 : FontWeight.w600,
                                      ),
                                      child: Text(context.t(k)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      height: 200,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Stack(
          alignment: Alignment.center,
          children: [
            for (final o in [0.0, 0.33, 0.66])
              Builder(
                builder: (_) {
                  final t = (_c.value + o) % 1.0;
                  return Container(
                    width: 96 + 104 * t,
                    height: 96 + 104 * t,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white.withValues(alpha: 0.5 * (1 - t)), width: 2),
                      color: Colors.white.withValues(alpha: 0.08 * (1 - t)),
                    ),
                  );
                },
              ),
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), shape: BoxShape.circle),
              alignment: Alignment.center,
              child: const Logo(size: 62, tile: false),
            ),
          ],
        ),
      ),
    );
  }
}
