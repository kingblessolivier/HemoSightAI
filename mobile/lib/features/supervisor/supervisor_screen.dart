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
  bool _names = false;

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
        icon: const GlassIcon(Icons.admin_panel_settings_outlined),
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
          children: [
            PeriodPicker(value: _period, onChanged: (p) => setState(() => _period = p)),
            const SizedBox(height: S.lg),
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
                  child: Kpi(label: context.t('screened'), value: CountUp(st.screened), icon: Icons.visibility_outlined),
                ),
                Reveal(
                  index: 1,
                  child: Kpi(
                    label: context.t('referred'),
                    value: CountUp(st.referred),
                    sub: '${pct(st.referralRate)} ${context.t('of_screened')}',
                    icon: Icons.bloodtype_outlined,
                    color: C.refer,
                  ),
                ),
                Reveal(
                  index: 2,
                  child: Kpi(
                    label: context.t('followup_completion'),
                    value: CountPct(st.followUpCompletion),
                    sub: context.t('overdue_n', args: {'n': st.overdue}),
                    icon: Icons.assignment_turned_in_outlined,
                    color: C.ok,
                  ),
                ),
                Reveal(
                  index: 3,
                  child: Kpi(
                    label: context.t('mean_hb'),
                    value: Text(st.meanHb == null ? '–' : st.meanHb!.toStringAsFixed(1)),
                    sub: context.t('tested_n', args: {'n': st.tested}),
                    icon: Icons.science_outlined,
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
                    const IconBadge(Icons.verified_outlined, color: C.ok, bg: C.okBg),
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
                    const IconBadge(Icons.refresh_rounded, color: C.warn, bg: C.warnBg),
                    const SizedBox(width: S.md),
                    Expanded(child: Text(context.t('retake_rate'), style: tt.titleSmall)),
                    CountPct(st.retakeRate, style: tt.headlineSmall?.copyWith(color: C.warn)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: S.md),
            Reveal(index: 6, child: WeeklyChart(stats: all)),
            SectionTitle(context.t('to_follow')),
            if (all.toFollow.isEmpty)
              Panel(child: EmptyState(icon: Icons.assignment_turned_in_outlined, title: context.t('fu_empty')))
            else
              Panel(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final (i, s) in all.toFollow.indexed) ...[if (i > 0) const Divider(indent: 72), _FollowRow(s: s, now: now)],
                ]),
              ),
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
            GroupBars(title: context.t('by_centre'), groups: st.byCentre, labelOf: (k) => k == '-' ? '–' : k),
            const SizedBox(height: S.md),
            GroupBars(title: context.t('by_risk'), groups: st.byRisk, labelOf: (k) => context.t('r_$k')),
            const SizedBox(height: S.md),
            Panel(
              child: Row(
                children: [
                  const IconBadge(Icons.memory_outlined),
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
            const SizedBox(height: S.xl),
            Panel(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: S.xl, vertical: S.xs),
                value: _names,
                onChanged: (v) => setState(() => _names = v),
                secondary: const Icon(Icons.badge_outlined, color: C.brand, size: 28),
                title: Text(context.t('include_names'), style: tt.titleMedium),
                subtitle: Text(context.t('include_names_sub'), style: tt.bodySmall),
              ),
            ),
            const SizedBox(height: S.lg),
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
                          ),
                          area: [app.district, app.sector, app.cell].where((e) => e.isNotEmpty).join(', '),
                          model: app.meta.name,
                          threshold: app.meta.threshold,
                          names: _names,
                          tr: (k, {args}) => app.t(k, args: args),
                          date: (d) => fmtDate(context, d),
                        );
                      } finally {
                        if (mounted) setState(() => _exporting = false);
                      }
                    },
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text(context.t('export_pdf')),
            ),
            const SizedBox(height: S.sm),
            OutlinedButton.icon(
              onPressed: _exporting ? null : () => shareCsv(items, names: _names),
              icon: const Icon(Icons.table_view_outlined),
              label: Text(context.t('export_csv')),
            ),
            const SizedBox(height: S.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.shield_outlined, size: 16, color: C.ok),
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

/// A referred child still waiting for a blood test: where to find them and how to call.
class _FollowRow extends StatelessWidget {
  const _FollowRow({required this.s, required this.now});
  final Screening s;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final late = s.overdue(now);
    final where = [s.village, if (s.isibo?.isNotEmpty ?? false) s.isibo!, if (s.healthCentre?.isNotEmpty ?? false) s.healthCentre!].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.sm, S.md),
      child: Row(children: [
        IconBadge(s.sex == 'F' ? Icons.face_3_outlined : Icons.face_outlined,
            color: late ? C.warn : C.brand, bg: late ? C.warnBg : C.brandSoft),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.displayName ?? context.t('slip_no_code'), style: tt.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(where, style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              late ? context.t('fu_overdue') : '${context.t('slip_go_before')} ${fmtShortDate(context, s.dueBy)}',
              style: tt.bodySmall?.copyWith(color: late ? C.warn : C.text2, fontWeight: FontWeight.w700),
            ),
          ]),
        ),
        if (s.caregiverPhone?.isNotEmpty ?? false)
          IconButton(
            tooltip: context.t('call'),
            onPressed: () => callPhone(s.caregiverPhone!),
            icon: const Icon(Icons.call_outlined, color: C.brand),
          ),
      ]),
    );
  }
}
