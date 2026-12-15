import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/data/stats.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import '../screening/child_form_screen.dart';
import '../settings/settings_screen.dart';
import '../shell/shell.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final now = DateTime.now();
    final r = periodRange(Period.thisMonth, now);
    return FutureBuilder(
      key: ValueKey(app.revision),
      future: Future.wait([app.db.screenings(), app.db.qualityEvents(from: r.from)]),
      builder: (context, snap) {
        final all = (snap.data?[0] as List<Screening>?) ?? const <Screening>[];
        final month = Stats(all.where((s) => !s.createdAt.isBefore(r.from!)).toList(), (snap.data?[1] as List<QualityEvent>?) ?? const [], now);
        final everything = Stats(all, const [], now);
        final tt = Theme.of(context).textTheme;
        final hour = now.hour;
        final greet = context.t(hour < 12 ? 'greet_morning' : (hour < 18 ? 'greet_afternoon' : 'greet_evening'));
        return SafeArea(
          bottom: false,
          child: CustomScrollView(slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(S.xl, S.lg, S.md, 0),
              sliver: SliverToBoxAdapter(
                child: Row(children: [
                  const Logo(size: 44),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(greet, style: tt.bodySmall),
                      Text(app.villages.isEmpty ? 'HemoSight' : (app.cell.isNotEmpty ? app.cell : app.villages.first),
                          style: tt.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  IconButton(
                    tooltip: context.t('settings_title'),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ]),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(S.xl, S.xl, S.xl, 0),
              sliver: SliverToBoxAdapter(child: _Hero(month: month)),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(S.xl, S.lg, S.xl, 0),
              sliver: SliverToBoxAdapter(child: _NewScreeningCard()),
            ),
            if (everything.pending > 0)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(S.xl, S.lg, S.xl, 0),
                sliver: SliverToBoxAdapter(
                  child: Panel(
                    onTap: () => Shell.goTo(context, 1),
                    padding: const EdgeInsets.all(S.lg),
                    child: Row(children: [
                      IconBadge(Icons.assignment_late_rounded,
                          color: everything.overdue > 0 ? C.warn : C.brand, bg: everything.overdue > 0 ? C.warnBg : C.brandSoft),
                      const SizedBox(width: S.md),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${everything.pending} ${context.t('followups_due').toLowerCase()}', style: tt.titleSmall),
                          if (everything.overdue > 0)
                            Text(context.t('overdue_n', args: {'n': everything.overdue}),
                                style: tt.bodySmall?.copyWith(color: C.warn, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: C.muted),
                    ]),
                  ),
                ),
              ),
            SliverPadding(
              padding: S.page,
              sliver: SliverToBoxAdapter(
                child: SectionTitle(context.t('recent'), action: all.isEmpty ? null : context.t('see_all'), onAction: () => Shell.goTo(context, 2)),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(S.xl, 0, S.xl, S.xxxl),
              sliver: SliverToBoxAdapter(
                child: all.isEmpty
                    ? Panel(
                        child: EmptyState(icon: Icons.remove_red_eye_outlined, title: context.t('no_screenings'), body: context.t('no_screenings_body')))
                    : Panel(
                        padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.xs),
                        child: Column(children: [
                          for (final (i, s) in all.take(5).indexed) ...[
                            if (i > 0) const Divider(),
                            ChildRow(s: s),
                          ],
                        ]),
                      ),
              ),
            ),
          ]),
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.month});
  final Stats month;

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white);
    return Container(
      padding: const EdgeInsets.all(S.xxl),
      decoration: BoxDecoration(gradient: C.heroGradient, borderRadius: R.heroR, boxShadow: Shadows.hero),
      child: Stack(children: [
        Positioned(
          right: -30,
          top: -40,
          child: Container(width: 140, height: 140, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.06))),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(context.t('this_month'), style: white.copyWith(fontWeight: FontWeight.w600, color: Colors.white70)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(40)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.wifi_off_rounded, size: 14, color: Colors.white),
                const SizedBox(width: 5),
                Text(context.t('offline_badge'), style: white.copyWith(fontSize: 11, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
          const SizedBox(height: S.md),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${month.screened}', style: white.copyWith(fontSize: 44, fontWeight: FontWeight.w800, height: 1, letterSpacing: -1.5)),
            const SizedBox(width: S.sm),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(context.t('children_screened'), style: white.copyWith(fontWeight: FontWeight.w600, color: Colors.white70)),
            ),
          ]),
          const SizedBox(height: S.xl),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.16)),
          const SizedBox(height: S.lg),
          Row(children: [
            Expanded(child: _HeroStat(label: context.t('referred'), value: '${month.referred}')),
            Expanded(child: _HeroStat(label: context.t('referral_rate'), value: pct(month.referralRate))),
            Expanded(child: _HeroStat(label: context.t('followup_completion'), value: pct(month.followUpCompletion))),
          ]),
        ]),
      ]),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
      ]);
}

class _NewScreeningCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Panel(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChildFormScreen())),
      padding: const EdgeInsets.all(S.lg),
      child: Row(children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: C.brand, borderRadius: BorderRadius.circular(18)),
          child: const Icon(Icons.add_a_photo_rounded, color: Colors.white),
        ),
        const SizedBox(width: S.lg),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t('new_screening'), style: tt.titleMedium),
            const SizedBox(height: 2),
            Text(context.t('new_screening_sub'), style: tt.bodySmall),
          ]),
        ),
        const Icon(Icons.arrow_forward_rounded, color: C.brand),
      ]),
    );
  }
}
