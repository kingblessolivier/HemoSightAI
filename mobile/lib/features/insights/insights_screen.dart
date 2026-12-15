import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/data/stats.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import 'charts.dart';

/// The health worker's own numbers.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  Period _period = Period.thisMonth;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final now = DateTime.now();
    final r = periodRange(_period, now);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('insights_title'))),
      body: FutureBuilder(
        key: ValueKey('${app.revision}-$_period'),
        future: Future.wait([app.db.screenings(from: r.from, to: r.to), app.db.screenings()]),
        builder: (context, snap) {
          final st = Stats(snap.data?[0] ?? const <Screening>[], const [], now);
          final all = Stats(snap.data?[1] ?? const <Screening>[], const [], now);
          return ListView(padding: const EdgeInsets.fromLTRB(S.xl, S.sm, S.xl, S.xxxl), children: [
            PeriodPicker(value: _period, onChanged: (p) => setState(() => _period = p)),
            const SizedBox(height: S.lg),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: S.md,
              crossAxisSpacing: S.md,
              childAspectRatio: 1.25,
              children: [
                Kpi(label: context.t('screened'), value: '${st.screened}', icon: Icons.remove_red_eye_rounded),
                Kpi(label: context.t('referred'), value: '${st.referred}', icon: Icons.bloodtype_rounded, tone: C.refer, toneBg: C.referBg),
                Kpi(label: context.t('referral_rate'), value: pct(st.referralRate), icon: Icons.percent_rounded, tone: C.warn, toneBg: C.warnBg),
                Kpi(
                  label: context.t('followup_completion'),
                  value: pct(st.followUpCompletion),
                  icon: Icons.assignment_turned_in_rounded,
                  tone: C.ok,
                  toneBg: C.okBg,
                ),
              ],
            ),
            const SizedBox(height: S.lg),
            WeeklyChart(stats: all),
            const SizedBox(height: S.lg),
            GroupBars(
              title: context.t('by_age'),
              groups: st.byAge,
              labelOf: (k) => context.t({'6-11': 'age_6_11', '12-23': 'age_12_23', '24-59': 'age_24_59'}[k]!),
            ),
            const SizedBox(height: S.lg),
            GroupBars(title: context.t('by_sex'), groups: st.bySex, labelOf: (k) => context.t(k == 'F' ? 'girls' : 'boys')),
          ]);
        },
      ),
    );
  }
}
