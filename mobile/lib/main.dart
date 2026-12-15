import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'core/theme/theme.dart';
import 'core/theme/tokens.dart';
import 'features/lock/lock_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/setup/setup_screen.dart';
import 'features/shell/shell.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: C.surface,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  runApp(const HemoSightApp());
}

class HemoSightApp extends StatefulWidget {
  const HemoSightApp({super.key});

  @override
  State<HemoSightApp> createState() => _HemoSightAppState();
}

class _HemoSightAppState extends State<HemoSightApp> {
  late final Future<AppState> _boot = Future.wait([
    AppState.create(),
    Future<void>.delayed(const Duration(milliseconds: 900)), // let the splash be seen
  ]).then((r) => r.first as AppState);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppState>(
      future: _boot,
      builder: (context, snap) {
        if (!snap.hasData) {
          return MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: const _Splash());
        }
        return AppScope(
          state: snap.data!,
          child: Builder(
            builder: (context) => MaterialApp(
              title: 'HemoSight',
              debugShowCheckedModeBanner: false,
              theme: buildTheme(),
              home: const _Root(),
            ),
          ),
        );
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Logo(size: 84),
          const SizedBox(height: S.xl),
          Text('HemoSight', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: S.xs),
          Text('AI anemia screening', style: Theme.of(context).textTheme.bodyMedium),
        ]),
      ),
    );
  }
}

/// Decides the first screen and locks the app after 5 minutes in the background.
class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> with WidgetsBindingObserver {
  DateTime? _pausedAt;
  static const _autoLock = Duration(minutes: 5);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _pausedAt = DateTime.now();
    if (state == AppLifecycleState.resumed && _pausedAt != null) {
      if (DateTime.now().difference(_pausedAt!) > _autoLock) {
        final app = AppScope.read(context);
        if (app.unlocked) {
          Navigator.of(context).popUntil((r) => r.isFirst);
          app.lock();
        }
      }
      _pausedAt = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final Widget child;
    if (!app.onboarded) {
      child = const OnboardingScreen();
    } else if (!app.setupDone) {
      child = const SetupScreen();
    } else if (!app.unlocked) {
      child = const LockScreen();
    } else {
      child = const Shell();
    }
    return AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: KeyedSubtree(key: ValueKey(child.runtimeType), child: child));
  }
}
