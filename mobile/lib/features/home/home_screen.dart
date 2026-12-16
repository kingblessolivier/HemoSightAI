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
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Stack(children: [
                  const _Header(),
                  Padding(
                    padding: EdgeInsets.fromLTRB(S.lg, MediaQuery.paddingOf(context).top + 150, S.lg, 0),
                    child: Reveal(child: _MonthCard(month: month, loaded: snap.hasData)),
                  ),
                ]),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(S.lg, S.lg, S.lg, S.xxxl),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Reveal(index: 1, child: _QuickActions(pending: everything.pending, overdue: everything.overdue)),
                    Reveal(
                      index: 2,
                      child: SectionTitle(context.t('recent'), action: all.isEmpty ? null : context.t('see_all'), onAction: () => Shell.goTo(context, 2)),
                    ),
                    Reveal(
                      index: 3,
                      child: all.isEmpty
                          ? Panel(
                              child: EmptyState(
                                icon: Icons.visibility_outlined,
                                title: context.t('no_screenings'),
                                action: context.t('new_screening'),
                                onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChildFormScreen())),
                              ),
                            )
                          : Panel(
                              padding: EdgeInsets.zero,
                              child: Column(children: [
                                for (final (i, s) in all.take(5).indexed) ...[if (i > 0) const Divider(indent: 72), ChildRow(s: s)],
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
  const _Header();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final hour = DateTime.now().hour;
    final greet = context.t(hour < 12 ? 'greet_morning' : (hour < 18 ? 'greet_afternoon' : 'greet_evening'));
    final place = [app.cell, app.sector].where((e) => e.isNotEmpty).join(', ');
    return SizedBox(
      height: MediaQuery.paddingOf(context).top + 250,
      child: BrandBackground(
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(S.xxl, S.lg, S.sm, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(fmtDay(context, DateTime.now()), style: const TextStyle(color: C.onDark2, fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(greet, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
                  if (place.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(children: [
                        const Icon(Icons.location_on_outlined, color: C.onDark2, size: 18),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(place,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onDark2, fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                      ]),
                    ),
                ]),
              ),
              IconButton(
                color: Colors.white,
                tooltip: context.t('settings_title'),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                icon: const Icon(Icons.settings_outlined, size: 26),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.month, required this.loaded});
  final Stats month;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    Widget stat(String label, Widget value) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DefaultTextStyle.merge(style: const TextStyle(color: C.ink, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.6), child: value),
            Text(label, style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        );
    return Container(
      decoration: BoxDecoration(color: C.surface, borderRadius: R.cardR, border: Border.all(color: C.line), boxShadow: Shadows.card),
      padding: const EdgeInsets.all(S.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.t('this_month').toUpperCase(), style: tt.labelSmall?.copyWith(color: C.text2)),
        const SizedBox(height: S.md),
        Row(children: [
          stat(context.t('screened'), CountUp(loaded ? month.screened : 0, key: ValueKey('s$loaded'))),
          stat(context.t('referred'), CountUp(loaded ? month.referred : 0, key: ValueKey('r$loaded'))),
          stat(context.t('fu_done'), CountPct(month.followUpCompletion, key: ValueKey('f$loaded'))),
        ]),
        const SizedBox(height: S.xl),
        FilledButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChildFormScreen())),
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(context.t('new_screening')),
        ),
      ]),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.pending, required this.overdue});
  final int pending, overdue;

  @override
  Widget build(BuildContext context) {
    Widget action(IconData icon, String label, VoidCallback onTap, {int badge = 0, Color badgeColor = C.brand}) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: S.md),
              child: Column(children: [
                Badge(
                  isLabelVisible: badge > 0,
                  label: Text('$badge'),
                  backgroundColor: badgeColor,
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
                    child: Icon(icon, color: C.brand, size: 28),
                  ),
                ),
                const SizedBox(height: S.sm),
                Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
        );
    return Panel(
      padding: const EdgeInsets.fromLTRB(S.sm, S.lg, S.sm, S.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(left: S.md), child: Text(context.t('quick'), style: Theme.of(context).textTheme.titleMedium)),
        const SizedBox(height: S.sm),
        Row(children: [
          action(Icons.assignment_outlined, context.t('nav_followups'), () => Shell.goTo(context, 1),
              badge: pending, badgeColor: overdue > 0 ? C.warn : C.brand),
          action(Icons.groups_outlined, context.t('children'), () => Shell.goTo(context, 2)),
          action(Icons.insights_outlined, context.t('nav_insights'), () => Shell.goTo(context, 3)),
          action(Icons.verified_user_outlined, context.t('supervisor'),
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupervisorScreen()))),
        ]),
      ]),
    );
  }
}
