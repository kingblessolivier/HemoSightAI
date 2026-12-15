import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/data/stats.dart';
import '../../core/export/export.dart';
import '../../core/security/pin.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import '../insights/charts.dart';

/// Supervisor dashboard behind its own PIN (decision D20).
class SupervisorScreen extends StatefulWidget {
  const SupervisorScreen({super.key});

  @override
  State<SupervisorScreen> createState() => _SupervisorScreenState();
}

class _SupervisorScreenState extends State<SupervisorScreen> {
  bool _open = false;
  String? _error;
  Period _period = Period.thisMonth;
  bool _exporting = false;

  Future<bool> _check(String pin) async {
    final app = context.app;
    final wait = app.pins.waitSeconds(PinKind.supervisor);
    if (wait == 0 && app.pins.verify(PinKind.supervisor, pin)) {
      setState(() => _open = true);
      return true;
    }
    final w = app.pins.waitSeconds(PinKind.supervisor);
    setState(() => _error = w > 0 ? context.t('locked_wait', args: {'s': w}) : context.t('pin_wrong'));
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    if (!_open) {
      return BrandPinScaffold(
        showBack: true,
        icon: const GlassIcon(Icons.admin_panel_settings_rounded),
        title: context.t('sup_title'),
        subtitle: context.t('sup_enter'),
        pad: PinPad(onComplete: _check, error: _error, onDark: true),
      );
    }
    final app = context.app;
    final now = DateTime.now();
    final r = periodRange(_period, now);
    return FutureBuilder(
      key: ValueKey('${app.revision}-$_period'),
      future: Future.wait([app.db.screenings(from: r.from, to: r.to), app.db.qualityEvents(from: r.from, to: r.to), app.db.screenings()]),
      builder: (context, snap) {
        final items = (snap.data?[0] as List<Screening>?) ?? const <Screening>[];
        final st = Stats(items, (snap.data?[1] as List<QualityEvent>?) ?? const [], now);
        final all = Stats((snap.data?[2] as List<Screening>?) ?? const <Screening>[], const [], now);
        return BrandPage(
          title: context.t('sup_title'),
          header: PeriodPicker(value: _period, onChanged: (p) => setState(() => _period = p)),
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: S.md,
              crossAxisSpacing: S.md,
              childAspectRatio: 1.1,
              children: [
                Reveal(
                  child: Kpi(label: context.t('screened'), value: CountUp(st.screened), icon: Icons.remove_red_eye_rounded),
                ),
                Reveal(
                  index: 1,
                  child: Kpi(
                    label: context.t('referred'),
                    value: CountUp(st.referred),
                    sub: '${pct(st.referralRate)} ${context.t('of_screened')}',
                    icon: Icons.bloodtype_rounded,
                    gradient: C.referGradient,
                  ),
                ),
                Reveal(
                  index: 2,
                  child: Kpi(
                    label: context.t('followup_completion'),
                    value: CountPct(st.followUpCompletion),
                    sub: context.t('overdue_n', args: {'n': st.overdue}),
                    icon: Icons.assignment_turned_in_rounded,
                    gradient: C.okGradient,
                  ),
                ),
                Reveal(
                  index: 3,
                  child: Kpi(
                    label: context.t('mean_hb'),
                    value: Text(st.meanHb == null ? '–' : st.meanHb!.toStringAsFixed(1)),
                    sub: context.t('tested_n', args: {'n': st.tested}),
                    icon: Icons.science_rounded,
                    gradient: C.violetGradient,
                  ),
                ),
              ],
            ),
            const SizedBox(height: S.md),
            Reveal(
              index: 4,
              child: Panel(
                child: Row(
                  children: [
                    const IconBadge(Icons.verified_rounded, gradient: C.okGradient),
                    const SizedBox(width: S.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.t('sup_ppv'), style: tt.titleSmall),
                          Text('${context.t('sup_ppv_note')} · ${context.t('tested_n', args: {'n': st.testedReferred})}', style: tt.bodySmall),
                        ],
                      ),
                    ),
                    CountPct(st.ppv, style: tt.headlineSmall?.copyWith(color: C.ok)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: S.md),
            Reveal(
              index: 5,
              child: Panel(
                child: Row(
                  children: [
                    const IconBadge(Icons.refresh_rounded, gradient: C.warnGradient),
                    const SizedBox(width: S.md),
                    Expanded(child: Text(context.t('retake_rate'), style: tt.titleSmall)),
                    CountPct(st.retakeRate, style: tt.headlineSmall?.copyWith(color: C.warn)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: S.md),
            Reveal(index: 6, child: WeeklyChart(stats: all)),
            SectionTitle(context.t('equity')),
            GroupBars(
              title: context.t('by_age'),
              groups: st.byAge,
              labelOf: (k) => context.t({'6-11': 'age_6_11', '12-23': 'age_12_23', '24-59': 'age_24_59'}[k]!),
            ),
            const SizedBox(height: S.md),
            GroupBars(title: context.t('by_sex'), groups: st.bySex, labelOf: (k) => context.t(k == 'F' ? 'girls' : 'boys')),
            const SizedBox(height: S.md),
            GroupBars(title: context.t('by_village'), groups: st.byVillage, labelOf: (k) => k),
            const SizedBox(height: S.md),
            Panel(
              child: Row(
                children: [
                  const IconBadge(Icons.memory_rounded, gradient: C.heroGradient),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('model_in_use'), style: tt.labelMedium),
                        Text(app.meta.name, style: tt.titleSmall),
                      ],
                    ),
                  ),
                  Text(app.meta.threshold.toStringAsFixed(3), style: tt.titleSmall?.copyWith(color: C.brand)),
                ],
              ),
            ),
            const SizedBox(height: S.xxl),
            FilledButton.icon(
              onPressed: _exporting
                  ? null
                  : () async {
                      setState(() => _exporting = true);
                      try {
                        await sharePdf(
                          stats: st,
                          periodLabel: app.t(
                            {
                              Period.thisMonth: 'period_this',
                              Period.lastMonth: 'period_last',
                              Period.threeMonths: 'period_3m',
                              Period.all: 'period_all',
                            }[_period]!,
                            lang: 'en',
                          ),
                          area: [app.sector, app.cell].where((e) => e.isNotEmpty).join(', '),
                          model: app.meta.name,
                          threshold: app.meta.threshold,
                        );
                      } finally {
                        if (mounted) setState(() => _exporting = false);
                      }
                    },
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label: Text(context.t('export_pdf')),
            ),
            const SizedBox(height: S.sm),
            OutlinedButton.icon(
              onPressed: _exporting ? null : () => shareCsv(items),
              icon: const Icon(Icons.table_view_rounded),
              label: Text(context.t('export_csv')),
            ),
            const SizedBox(height: S.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.shield_rounded, size: 16, color: C.ok),
                const SizedBox(width: S.xs),
                Text(context.t('export_note'), style: tt.bodySmall),
              ],
            ),
          ],
        );
      },
    );
  }
}
