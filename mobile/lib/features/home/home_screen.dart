import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/data/stats.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import '../screening/child_form_screen.dart';
import '../insights/insights_screen.dart';
import '../screening/result_screen.dart';
import '../shell/shell.dart';
import '../supervisor/supervisor_screen.dart';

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
        future: app.db.screenings(),
        builder: (context, snap) {
          final all = snap.data ?? const <Screening>[];
          final month = Stats(all.where((s) => !s.createdAt.isBefore(r.from!)).toList(), const [], now);
          final everything = Stats(all, const [], now);
          final due = everything.pending;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Stack(children: [
                  _Header(due: due, overdue: everything.overdue > 0),
                  Padding(
                    padding: EdgeInsets.fromLTRB(S.lg, MediaQuery.paddingOf(context).top + 128, S.lg, 0),
                    child: Reveal(child: _StartCard(month: month, loaded: snap.hasData)),
                  ),
                ]),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(S.lg, S.lg, S.lg, S.xxxl),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const Reveal(index: 1, child: _QuickActions()),
                    Reveal(
                      index: 2,
                      child: SectionTitle(context.t('recent'), action: all.isEmpty ? null : context.t('see_all'), onAction: () => Shell.goTo(context, Shell.children)),
                    ),
                    Reveal(
                      index: 3,
                      child: all.isEmpty
                          ? EmptyState(
                              icon: Icons.visibility_outlined,
                              title: context.t('no_screenings'),
                              action: context.t('new_screening'),
                              onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChildFormScreen())),
                            )
                          : Panel(
                              padding: EdgeInsets.zero,
                              child: Column(children: [
                                for (final (i, s) in all.take(5).indexed) ...[
                                  if (i > 0) const Divider(indent: 72),
                                  ChildRow(s: s, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(screening: s)))),
                                ],
                              ]),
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
  const _Header({required this.due, required this.overdue});
  final int due;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final hour = DateTime.now().hour;
    final greet = context.t(hour < 12 ? 'greet_morning' : (hour < 18 ? 'greet_afternoon' : 'greet_evening'));
    final place = app.cell.isNotEmpty ? app.cell : app.sector;
    final top = [if (place.isNotEmpty) place, fmtDay(context, DateTime.now())].join(' · ');
    return SizedBox(
      height: MediaQuery.paddingOf(context).top + 210,
      child: BrandBackground(
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(S.xxl, S.xl, S.xl, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(top, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onDark2, fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(greet, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
                ]),
              ),
              // Follow-ups bell, like the reference's notification button.
              Material(
                color: Colors.white.withValues(alpha: 0.12),
                shape: const CircleBorder(),
                child: IconButton(
                  padding: const EdgeInsets.all(14),
                  tooltip: context.t('nav_followups'),
                  onPressed: () => Shell.goTo(context, Shell.followUps),
                  icon: Badge(
                    isLabelVisible: due > 0,
                    backgroundColor: overdue ? C.warn : C.refer,
                    label: Text('$due'),
                    child: const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 28),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// White hero card overlapping the header: one line of this month's numbers, a big
/// question, and one field-like button that starts a screening.
class _StartCard extends StatelessWidget {
  const _StartCard({required this.month, required this.loaded});
  final Stats month;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final line = loaded
        ? '${context.t('this_month')} · ${month.screened} ${context.t('screened').toLowerCase()} · ${month.referred} ${context.t('referred').toLowerCase()}'
        : context.t('this_month');
    return Container(
      decoration: BoxDecoration(color: C.surface, borderRadius: R.cardR, boxShadow: Shadows.card),
      padding: const EdgeInsets.fromLTRB(S.xxl, S.xxl, S.xxl, S.xxl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(line.toUpperCase(), style: tt.labelSmall?.copyWith(color: C.text2, letterSpacing: 1.2)),
        const SizedBox(height: S.sm),
        Text(context.t('home_question'), style: const TextStyle(color: C.ink, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.15)),
        const SizedBox(height: S.xl),
        Material(
          color: C.bg,
          borderRadius: R.controlR,
          child: InkWell(
            borderRadius: R.controlR,
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChildFormScreen())),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.md, S.md),
              child: Row(children: [
                const Icon(Icons.photo_camera_outlined, color: C.text2, size: 26),
                const SizedBox(width: S.md),
                Expanded(child: Text(context.t('new_screening'), style: const TextStyle(color: C.text2, fontSize: 18, fontWeight: FontWeight.w500))),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: C.brand, borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.arrow_forward_rounded, color: Colors.white),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// One bordered card with four plain outline icons and labels.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: S.lg),
              child: Column(children: [
                Icon(icon, color: C.brand, size: 32),
                const SizedBox(height: S.sm),
                Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
        );
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: S.xs, vertical: S.xs),
      child: Row(children: [
        action(Icons.assignment_outlined, context.t('nav_followups'), () => Shell.goTo(context, Shell.followUps)),
        action(Icons.groups_outlined, context.t('children'), () => Shell.goTo(context, Shell.children)),
        action(Icons.insights_outlined, context.t('nav_insights'), () => open(const InsightsScreen())),
        action(Icons.description_outlined, context.t('reports'), () => open(const SupervisorScreen())),
      ]),
    );
  }
}
