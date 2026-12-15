import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/data/stats.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';

/// Weekly screenings (bar) with the referred part stacked in the referral colour.
class WeeklyChart extends StatelessWidget {
  const WeeklyChart({super.key, required this.stats});
  final Stats stats;

  @override
  Widget build(BuildContext context) {
    final weeks = stats.weekly();
    final maxY = weeks.fold<int>(0, (m, w) => w.screened > m ? w.screened : m);
    final tt = Theme.of(context).textTheme;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('weekly'), style: tt.titleSmall),
          const SizedBox(height: S.xs),
          Row(
            children: [
              _Legend(color: C.brand, label: context.t('screened')),
              const SizedBox(width: S.lg),
              _Legend(color: C.refer, label: context.t('referred')),
            ],
          ),
          const SizedBox(height: S.lg),
          SizedBox(
            height: 160,
            child: BarChart(
              BarChartData(
                maxY: (maxY == 0 ? 4 : maxY * 1.25).toDouble(),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY <= 4 ? 1 : (maxY / 4).ceilToDouble(),
                  getDrawingHorizontalLine: (_) => const FlLine(color: C.line, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: maxY <= 4 ? 1 : (maxY / 4).ceilToDouble(),
                      // Only whole-number ticks; the top edge (maxY) is not a tick.
                      getTitlesWidget: (v, m) =>
                          v != v.roundToDouble() || v >= m.max ? const SizedBox.shrink() : Text(v.toInt().toString(), style: tt.labelSmall),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        // Every other week, counted back from the latest so the newest date always shows.
                        if ((weeks.length - 1 - i).isOdd) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(fmtShortDate(context, weeks[i].start), style: tt.labelSmall),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => C.ink,
                    getTooltipItem: (g, _, rod, _) => BarTooltipItem(
                      '${weeks[g.x].screened} · ${weeks[g.x].referred} ${context.t('referred').toLowerCase()}',
                      const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
                barGroups: [
                  for (final (i, w) in weeks.indexed)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: w.screened.toDouble(),
                          width: 18,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                          color: C.brand,
                          rodStackItems: [
                            BarChartRodStackItem(0, w.referred.toDouble(), C.refer),
                            BarChartRodStackItem(w.referred.toDouble(), w.screened.toDouble(), C.brand),
                          ],
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}

/// Horizontal bars: screened per group, referred share in the label.
class GroupBars extends StatelessWidget {
  const GroupBars({super.key, required this.title, required this.groups, required this.labelOf});
  final String title;
  final Map<String, GroupStat> groups;
  final String Function(String key) labelOf;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final max = groups.values.fold<int>(0, (m, g) => g.screened > m ? g.screened : m);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: tt.titleSmall),
          const SizedBox(height: S.md),
          if (groups.isEmpty) Text(context.t('no_data'), style: tt.bodySmall),
          for (final e in groups.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: S.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(labelOf(e.key), style: tt.labelMedium?.copyWith(color: C.ink)),
                      ),
                      Text('${e.value.screened}', style: tt.titleSmall),
                      Text('  ·  ${pct(e.value.rate)} ${context.t('referred').toLowerCase()}', style: tt.labelSmall),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LayoutBuilder(
                    builder: (context, c) => Stack(
                      children: [
                        Container(
                          height: 12,
                          decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(8)),
                        ),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: max == 0 ? 0 : e.value.screened / max),
                          duration: M.slow,
                          curve: M.curve,
                          builder: (_, v, _) => Container(
                            height: 12,
                            width: c.maxWidth * v,
                            decoration: BoxDecoration(gradient: C.heroGradient, borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: max == 0 ? 0 : e.value.referred / max),
                          duration: M.slow,
                          curve: M.curve,
                          builder: (_, v, _) => Container(
                            height: 12,
                            width: c.maxWidth * v,
                            decoration: BoxDecoration(gradient: C.referGradient, borderRadius: BorderRadius.circular(8)),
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
    );
  }
}

/// Period switch shown inside the gradient header.
class PeriodPicker extends StatelessWidget {
  const PeriodPicker({super.key, required this.value, required this.onChanged});
  final Period value;
  final ValueChanged<Period> onChanged;

  @override
  Widget build(BuildContext context) {
    final items = {Period.thisMonth: 'period_this', Period.lastMonth: 'period_last', Period.threeMonths: 'period_3m', Period.all: 'period_all'};
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final e in items.entries)
            Padding(
              padding: const EdgeInsets.only(right: S.sm),
              child: GlassChip(label: context.t(e.value), selected: value == e.key, onTap: () => onChanged(e.key)),
            ),
        ],
      ),
    );
  }
}
