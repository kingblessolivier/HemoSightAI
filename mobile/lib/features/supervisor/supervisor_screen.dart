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
      return Scaffold(
        appBar: AppBar(title: Text(context.t('sup_title'))),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(S.xl),
              child: Column(children: [
                const IconBadge(Icons.admin_panel_settings_rounded, size: 72),
                const SizedBox(height: S.lg),
                Text(context.t('sup_enter'), style: tt.titleLarge, textAlign: TextAlign.center),
                const SizedBox(height: S.xxl),
                PinPad(onComplete: _check, error: _error),
              ]),
            ),
          ),
        ),
      );
    }
    final app = context.app;
    final now = DateTime.now();
    final r = periodRange(_period, now);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('sup_title'))),
      body: FutureBuilder(
        key: ValueKey('${app.revision}-$_period'),
        future: Future.wait([app.db.screenings(from: r.from, to: r.to), app.db.qualityEvents(from: r.from, to: r.to), app.db.screenings()]),
        builder: (context, snap) {
          final items = (snap.data?[0] as List<Screening>?) ?? const <Screening>[];
          final st = Stats(items, (snap.data?[1] as List<QualityEvent>?) ?? const [], now);
          final all = Stats((snap.data?[2] as List<Screening>?) ?? const <Screening>[], const [], now);
          return ListView(padding: const EdgeInsets.fromLTRB(S.xl, S.sm, S.xl, S.xxxl), children: [
            PeriodPicker(value: _period, onChanged: (p) => setState(() => _period = p)),
            SectionTitle(context.t('kpis')),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: S.md,
              crossAxisSpacing: S.md,
              childAspectRatio: 1.15,
              children: [
                Kpi(label: context.t('screened'), value: '${st.screened}', icon: Icons.remove_red_eye_rounded),
                Kpi(
                  label: context.t('referred'),
                  value: '${st.referred}',
                  sub: '${pct(st.referralRate)} ${context.t('of_screened')}',
                  icon: Icons.bloodtype_rounded,
                  tone: C.refer,
                  toneBg: C.referBg,
                ),
                Kpi(
                  label: context.t('followup_completion'),
                  value: pct(st.followUpCompletion),
                  sub: context.t('overdue_n', args: {'n': st.overdue}),
                  icon: Icons.assignment_turned_in_rounded,
                  tone: C.ok,
                  toneBg: C.okBg,
                ),
                Kpi(
                  label: context.t('mean_hb'),
                  value: st.meanHb == null ? '–' : '${st.meanHb!.toStringAsFixed(1)} g/dL',
                  sub: context.t('tested_n', args: {'n': st.tested}),
                  icon: Icons.science_rounded,
                  tone: C.brandDeep,
                ),
              ],
            ),
            const SizedBox(height: S.md),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const IconBadge(Icons.verified_rounded, color: C.ok, bg: C.okBg, size: 36),
                  const SizedBox(width: S.md),
                  Expanded(child: Text(context.t('sup_ppv'), style: tt.titleSmall)),
                  Text(pct(st.ppv), style: tt.headlineSmall),
                ]),
                const SizedBox(height: S.sm),
                Text('${context.t('tested_n', args: {'n': st.testedReferred})} · ${context.t('sup_ppv_note')}', style: tt.bodySmall),
              ]),
            ),
            SectionTitle(context.t('quality')),
            Panel(
              child: Row(children: [
                IconBadge(Icons.refresh_rounded, color: C.warn, bg: C.warnBg),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.t('retake_rate'), style: tt.titleSmall),
                    Text(context.t('retake_note'), style: tt.bodySmall),
                  ]),
                ),
                Text(pct(st.retakeRate), style: tt.headlineSmall),
              ]),
            ),
            const SizedBox(height: S.md),
            WeeklyChart(stats: all),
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
            SectionTitle(context.t('model_in_use')),
            Panel(
              child: Row(children: [
                const IconBadge(Icons.memory_rounded),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(app.meta.name, style: tt.titleSmall),
                    Text('${context.t('threshold')}: ${app.meta.threshold.toStringAsFixed(3)}', style: tt.bodySmall),
                  ]),
                ),
              ]),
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
                          periodLabel: app.t({Period.thisMonth: 'period_this', Period.lastMonth: 'period_last', Period.threeMonths: 'period_3m', Period.all: 'period_all'}[_period]!, lang: 'en'),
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
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.shield_outlined, size: 18, color: C.muted),
              const SizedBox(width: S.sm),
              Expanded(child: Text(context.t('export_note'), style: tt.bodySmall)),
            ]),
          ]);
        },
      ),
    );
  }
}
