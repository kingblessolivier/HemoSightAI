import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/theme/tokens.dart';
import '../followups/followups_screen.dart';
import '../history/history_screen.dart';
import '../home/home_screen.dart';
import '../insights/insights_screen.dart';

/// Main screen with the bottom navigation bar.
class Shell extends StatefulWidget {
  const Shell({super.key});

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
    return Scaffold(
      body: FadeTransition(
        opacity: _a,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(_a),
          child: IndexedStack(index: _tab, children: const [HomeScreen(), FollowUpsScreen(), HistoryScreen(), InsightsScreen()]),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: C.line)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _go,
          destinations: [
            NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: context.t('nav_home')),
            NavigationDestination(
              icon: const Icon(Icons.assignment_outlined),
              selectedIcon: const Icon(Icons.assignment_rounded),
              label: context.t('nav_followups'),
            ),
            NavigationDestination(icon: const Icon(Icons.history_rounded), selectedIcon: const Icon(Icons.history_rounded), label: context.t('nav_history')),
            NavigationDestination(
              icon: const Icon(Icons.insights_outlined),
              selectedIcon: const Icon(Icons.insights_rounded),
              label: context.t('nav_insights'),
            ),
          ],
        ),
      ),
    );
  }
}
