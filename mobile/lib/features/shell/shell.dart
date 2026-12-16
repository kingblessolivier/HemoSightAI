import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/theme/tokens.dart';
import '../followups/followups_screen.dart';
import '../history/history_screen.dart';
import '../home/home_screen.dart';
import '../me/me_screen.dart';

/// Main screen with the bottom navigation bar: Home, Follow-ups, Children, Me
/// (the same four-tab layout as the reference design, D28).
class Shell extends StatefulWidget {
  const Shell({super.key});

  static const home = 0, followUps = 1, children = 2, me = 3;

  static void goTo(BuildContext context, int tab) => context.findAncestorStateOfType<_ShellState>()?._go(tab);

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin {
  int _tab = 0;
  // Cross-fades the tabs; IndexedStack keeps each tab's scroll and search state.
  late final _switch = AnimationController(vsync: this, duration: M.med, value: 1);
  late final _a = CurvedAnimation(parent: _switch, curve: M.emphasized);

  void _go(int t) {
    if (t == _tab) return;
    setState(() => _tab = t);
    _switch.forward(from: 0);
  }

  @override
  void dispose() {
    _switch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Scaffold(
      body: FadeTransition(
        opacity: _a,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(_a),
          child: IndexedStack(index: _tab, children: const [HomeScreen(), FollowUpsScreen(), HistoryScreen(), MeScreen()]),
        ),
      ),
      bottomNavigationBar: FutureBuilder(
        key: ValueKey(app.revision),
        future: app.db.screenings(),
        builder: (context, snap) {
          final now = DateTime.now();
          final due = (snap.data ?? const <Screening>[]).where((s) => s.referred && s.pending).toList();
          final overdue = due.any((s) => s.overdue(now));
          return NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: _go,
            destinations: [
              NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: context.t('nav_home')),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: due.isNotEmpty,
                  backgroundColor: overdue ? C.warn : C.refer,
                  label: Text('${due.length}'),
                  child: const Icon(Icons.assignment_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: due.isNotEmpty,
                  backgroundColor: overdue ? C.warn : C.refer,
                  label: Text('${due.length}'),
                  child: const Icon(Icons.assignment_rounded),
                ),
                label: context.t('nav_followups'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.groups_outlined),
                selectedIcon: const Icon(Icons.groups_rounded),
                label: context.t('children'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.account_circle_outlined),
                selectedIcon: const Icon(Icons.account_circle_rounded),
                label: context.t('nav_me'),
              ),
            ],
          );
        },
      ),
    );
  }
}
