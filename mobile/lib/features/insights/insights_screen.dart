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
    return FutureBuilder(
      key: ValueKey('${app.revision}-$_period'),
      future: Future.wait([app.db.screenings(from: r.from, to: r.to), app.db.screenings()]),
      builder: (context, snap) {
        final st = Stats(snap.data?[0] ?? const <Screening>[], const [], now);
        final all = Stats(snap.data?[1] ?? const <Screening>[], const [], now);
        return BrandPage(
          title: context.t('insights_title'),
          large: true,
          header: PeriodPicker(value: _period, onChanged: (p) => setState(() => _period = p)),
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: S.md,
              crossAxisSpacing: S.md,
              childAspectRatio: 1.2,
              children: [
                Reveal(
                  child: Kpi(label: context.t('screened'), value: CountUp(st.screened), icon: Icons.remove_red_eye_rounded),
                ),
                Reveal(
                  index: 1,
                  child: Kpi(label: context.t('referred'), value: CountUp(st.referred), icon: Icons.bloodtype_rounded, gradient: C.referGradient),
                ),
                Reveal(
                  index: 2,
                  child: Kpi(label: context.t('referral_rate'), value: CountPct(st.referralRate), icon: Icons.percent_rounded, gradient: C.violetGradient),
                ),
                Reveal(
                  index: 3,
                  child: Kpi(
                    label: context.t('followup_completion'),
                    value: CountPct(st.followUpCompletion),
                    icon: Icons.assignment_turned_in_rounded,
                    gradient: C.okGradient,
                  ),
                ),
              ],
            ),
            const SizedBox(height: S.lg),
            Reveal(index: 4, child: WeeklyChart(stats: all)),
            const SizedBox(height: S.lg),
            Reveal(
              index: 5,
              child: GroupBars(
                title: context.t('by_age'),
                groups: st.byAge,
                labelOf: (k) => context.t({'6-11': 'age_6_11', '12-23': 'age_12_23', '24-59': 'age_24_59'}[k]!),
              ),
            ),
            const SizedBox(height: S.lg),
            Reveal(
              index: 6,
              child: GroupBars(title: context.t('by_sex'), groups: st.bySex, labelOf: (k) => context.t(k == 'F' ? 'girls' : 'boys')),
            ),
          ],
        );
      },
    );
  }
}
