import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: FutureBuilder(
        key: ValueKey(app.revision),
        future: Future.wait([app.db.screenings(), app.db.qualityEvents(from: r.from)]),
        builder: (context, snap) {
          final all = (snap.data?[0] as List<Screening>?) ?? const <Screening>[];
          final month = Stats(all.where((s) => !s.createdAt.isBefore(r.from!)).toList(), (snap.data?[1] as List<QualityEvent>?) ?? const [], now);
          final everything = Stats(all, const [], now);
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _Header(month: month, loaded: snap.hasData),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(S.xl, S.xl, S.xl, S.xxxl),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (everything.pending > 0) Reveal(index: 1, child: _FollowUpCard(stats: everything)),
                    Reveal(
                      index: 2,
                      child: SectionTitle(context.t('recent'), action: all.isEmpty ? null : context.t('see_all'), onAction: () => Shell.goTo(context, 2)),
                    ),
                    Reveal(
                      index: 3,
                      child: all.isEmpty
                          ? Panel(
                              child: EmptyState(icon: Icons.remove_red_eye_rounded, title: context.t('no_screenings')),
                            )
                          : Panel(
                              padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.xs),
                              child: Column(
                                children: [
                                  for (final (i, s) in all.take(5).indexed) ...[if (i > 0) const Divider(), ChildRow(s: s)],
                                ],
                              ),
                            ),
                    ),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.month, required this.loaded});
  final Stats month;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final hour = DateTime.now().hour;
    final greet = context.t(hour < 12 ? 'greet_morning' : (hour < 18 ? 'greet_afternoon' : 'greet_evening'));
    final place = app.cell.isNotEmpty ? app.cell : (app.villages.isEmpty ? 'HemoSight' : app.villages.first);
    return GradientHeader(
      bottomPadding: S.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 60,
            child: Row(
              children: [
                const SizedBox(width: S.xl),
                const Logo(size: 44, tile: false),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        greet,
                        style: const TextStyle(color: C.onDark2, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3),
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: context.t('offline_badge'),
                  child: const Icon(Icons.wifi_off_rounded, size: 20, color: C.onDark2),
                ),
                IconButton(
                  tooltip: context.t('settings_title'),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                  icon: const Icon(Icons.settings_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(S.xl, S.xl, S.xl, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t('this_month').toUpperCase(),
                  style: const TextStyle(color: C.onDark2, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2),
                ),
                const SizedBox(height: S.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    CountUp(
                      loaded ? month.screened : 0,
                      key: ValueKey(loaded),
                      style: const TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w800, height: 1, letterSpacing: -2),
                    ),
                    const SizedBox(width: S.sm),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        context.t('children_screened'),
                        style: const TextStyle(color: C.onDark2, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: S.xl),
                Row(
                  children: [
                    Expanded(
                      child: _GlassStat(
                        label: context.t('referred'),
                        value: CountUp(month.referred, key: ValueKey('r$loaded')),
                      ),
                    ),
                    const SizedBox(width: S.sm),
                    Expanded(
                      child: _GlassStat(
                        label: context.t('referral_rate'),
                        value: CountPct(month.referralRate, key: ValueKey('p$loaded')),
                      ),
                    ),
                    const SizedBox(width: S.sm),
                    Expanded(
                      child: _GlassStat(
                        label: context.t('followup_completion'),
                        value: CountPct(month.followUpCompletion, key: ValueKey('f$loaded')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: S.xl),
                const _NewScreeningButton(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassStat extends StatelessWidget {
  const _GlassStat({required this.label, required this.value});
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(S.md, S.md, S.sm, S.md),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
          child: value,
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: C.onDark2, fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _NewScreeningButton extends StatelessWidget {
  const _NewScreeningButton();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChildFormScreen())),
        child: Padding(
          padding: const EdgeInsets.all(S.md),
          child: Row(
            children: [
              const IconBadge(Icons.add_a_photo_rounded, size: 46, gradient: C.referGradient),
              const SizedBox(width: S.md),
              Expanded(
                child: Text(
                  context.t('new_screening'),
                  style: const TextStyle(color: C.ink, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.2),
                ),
              ),
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(color: C.brand, shape: BoxShape.circle),
                child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FollowUpCard extends StatelessWidget {
  const _FollowUpCard({required this.stats});
  final Stats stats;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final late = stats.overdue > 0;
    return Panel(
      onTap: () => Shell.goTo(context, 1),
      padding: const EdgeInsets.all(S.lg),
      child: Row(
        children: [
          IconBadge(Icons.assignment_late_rounded, gradient: late ? C.warnGradient : C.heroGradient),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${stats.pending} ${context.t('followups_due').toLowerCase()}', style: tt.titleSmall),
                if (late)
                  Text(
                    context.t('overdue_n', args: {'n': stats.overdue}),
                    style: tt.bodySmall?.copyWith(color: C.warn, fontWeight: FontWeight.w800),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.brand),
        ],
      ),
    );
  }
}
