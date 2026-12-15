import 'package:flutter/material.dart';

import '../../app_state.dart';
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

class _ShellState extends State<Shell> {
  int _tab = 0;

  void _go(int t) => setState(() => _tab = t);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [HomeScreen(), FollowUpsScreen(), HistoryScreen(), InsightsScreen()]),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE3E8F2)))),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _go,
          destinations: [
            NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: context.t('nav_home')),
            NavigationDestination(
                icon: const Icon(Icons.assignment_outlined), selectedIcon: const Icon(Icons.assignment_rounded), label: context.t('nav_followups')),
            NavigationDestination(icon: const Icon(Icons.history_rounded), selectedIcon: const Icon(Icons.history_rounded), label: context.t('nav_history')),
            NavigationDestination(
                icon: const Icon(Icons.insights_outlined), selectedIcon: const Icon(Icons.insights_rounded), label: context.t('nav_insights')),
          ],
        ),
      ),
    );
  }
}
