import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'core/theme/theme.dart';
import 'core/theme/tokens.dart';
import 'features/lock/lock_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/setup/setup_screen.dart';
import 'features/shell/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: C.surface,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const HemoSightApp());
}

class HemoSightApp extends StatefulWidget {
  const HemoSightApp({super.key});

  @override
  State<HemoSightApp> createState() => _HemoSightAppState();
}

class _HemoSightAppState extends State<HemoSightApp> {
  // Keeps the MaterialApp (and the running splash animation) alive when AppScope is
  // wrapped around it once the app state has loaded.
  final _appKey = GlobalKey();
  AppState? _state;
  bool _introDone = false;

  @override
  void initState() {
    super.initState();
    AppState.create().then((s) {
      if (mounted) setState(() => _state = s);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ready = _state != null && _introDone;
    final app = MaterialApp(
      key: _appKey,
      title: 'HemoSight',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: AnimatedSwitcher(
        duration: M.slow,
        switchInCurve: M.emphasized,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(scale: Tween(begin: 1.04, end: 1.0).animate(a), child: child),
        ),
        child: ready ? const _Root(key: ValueKey('root')) : _Splash(key: const ValueKey('splash'), onDone: () => setState(() => _introDone = true)),
      ),
    );
    return _state == null ? app : AppScope(state: _state!, child: app);
  }
}

/// Opening animation: a brand gradient grows out from the logo to fill the screen, a
/// light ring runs ahead of it, then the logo lifts and the name fades in.
/// Starts on the same dark blue and logo as the Android launch screen, so the hand-off
/// from the system splash is seamless.
class _Splash extends StatefulWidget {
  const _Splash({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<_Splash> createState() => _SplashState();
}

class _SplashState extends State<_Splash> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _seg(double a, double b, [Curve curve = M.emphasized]) => curve.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: C.brandNight,
        body: LayoutBuilder(
          builder: (context, box) {
            final cover = math.sqrt(box.maxWidth * box.maxWidth + box.maxHeight * box.maxHeight);
            return AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final grow = _seg(0.0, 0.62, Curves.easeInOutCubic);
                final ring = _seg(0.05, 0.75, Curves.easeOutCubic);
                final lift = _seg(0.5, 0.8);
                final text = _seg(0.58, 0.92);
                final pulse = math.sin(math.pi * _seg(0.0, 0.5, Curves.easeInOut));
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    // light ring running ahead of the fill
                    Container(
                      width: cover * 1.15 * ring,
                      height: cover * 1.15 * ring,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            C.brandBright.withValues(alpha: 0),
                            C.brandBright.withValues(alpha: 0.35 * (1 - ring)),
                          ],
                          stops: const [0.72, 1],
                        ),
                      ),
                    ),
                    // the growing gradient
                    Container(
                      width: cover * grow,
                      height: cover * grow,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [C.brandBright, C.brand, C.brandDeep], stops: [0, 0.5, 1]),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(0, -34 * lift),
                      child: Transform.scale(
                        scale: 1 + 0.06 * pulse - 0.12 * lift,
                        child: Image.asset('assets/brand/symbol_white.png', width: 167, filterQuality: FilterQuality.medium),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(0, 58 + 14 * (1 - text)),
                      child: Opacity(
                        opacity: text,
                        child: const Text(
                          'HemoSight',
                          style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.8),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Decides the first screen and locks the app after 5 minutes in the background.
class _Root extends StatefulWidget {
  const _Root({super.key});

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
    return AnimatedSwitcher(
      duration: M.slow,
      switchInCurve: M.emphasized,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(a),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(child.runtimeType), child: child),
    );
  }
}
