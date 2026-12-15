import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';

class _Page {
  const _Page(this.icon, this.title, this.body, this.color, this.gradient, this.chips);
  final IconData icon;
  final String title, body;
  final Color color;
  final LinearGradient gradient;
  final List<IconData> chips;
}

const _pages = [
  _Page(Icons.remove_red_eye_rounded, 'ob1_title', 'ob1_body', C.brand, C.heroGradient, [Icons.child_care_rounded, Icons.photo_camera_rounded]),
  _Page(Icons.wb_sunny_rounded, 'ob2_title', 'ob2_body', Color(0xFFE07B00), C.warnGradient, [Icons.flash_off_rounded, Icons.touch_app_rounded]),
  _Page(Icons.lock_rounded, 'ob3_title', 'ob3_body', C.ok, C.okGradient, [Icons.wifi_off_rounded, Icons.no_photography_rounded]),
  _Page(Icons.bloodtype_rounded, 'ob4_title', 'ob4_body', C.refer, C.referGradient, [Icons.local_hospital_rounded, Icons.science_rounded]),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  final _ctrl = PageController();
  late final _float = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  int _i = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    _float.dispose();
    super.dispose();
  }

  void _next() {
    if (_i < _pages.length - 1) {
      _ctrl.nextPage(duration: M.slow, curve: M.emphasized);
    } else {
      context.app.finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final last = _i == _pages.length - 1;
    final page = _pages[_i];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: C.bg,
        body: LayoutBuilder(
          builder: (context, box) {
            final artH = box.maxHeight * 0.56;
            return Stack(
              children: [
                // colour block: its gradient blends from page to page
                AnimatedContainer(
                  duration: M.slow,
                  curve: M.curve,
                  height: artH,
                  decoration: BoxDecoration(
                    gradient: page.gradient,
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(44)),
                  ),
                ),
                PageView.builder(
                  controller: _ctrl,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _i = i),
                  itemBuilder: (context, i) => Column(
                    children: [
                      SizedBox(
                        height: artH,
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 56),
                            child: Center(
                              child: _Illustration(page: _pages[i], size: (artH * 0.62).clamp(180.0, 290.0), float: _float),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(S.xxl, S.xxl, S.xxl, 0),
                          child: Column(
                            children: [
                              Text(context.t(_pages[i].title), style: tt.displaySmall?.copyWith(fontSize: 28), textAlign: TextAlign.center),
                              const SizedBox(height: S.md),
                              Text(
                                context.t(_pages[i].body),
                                style: tt.bodyLarge?.copyWith(color: C.text2),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(S.xl, S.sm, S.sm, 0),
                    child: Row(
                      children: [
                        const Logo(size: 34, tile: false),
                        const SizedBox(width: S.sm),
                        const Text(
                          'HemoSight',
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3),
                        ),
                        const Spacer(),
                        const LangToggle(onDark: true),
                        AnimatedOpacity(
                          duration: M.fast,
                          opacity: last ? 0 : 1,
                          child: TextButton(
                            style: TextButton.styleFrom(foregroundColor: Colors.white),
                            onPressed: last ? null : () => context.app.finishOnboarding(),
                            child: Text(context.t('skip')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: S.xl,
                  right: S.xl,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: S.xl),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(_pages.length, (i) {
                              final on = i == _i;
                              return AnimatedContainer(
                                duration: M.med,
                                curve: M.curve,
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                width: on ? 28 : 8,
                                height: 8,
                                decoration: BoxDecoration(color: on ? page.color : C.line, borderRadius: BorderRadius.circular(8)),
                              );
                            }),
                          ),
                          const SizedBox(height: S.xxl),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: C.ink),
                            onPressed: _next,
                            child: AnimatedSwitcher(
                              duration: M.fast,
                              child: Row(
                                key: ValueKey(last),
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(context.t(last ? 'get_started' : 'next')),
                                  const SizedBox(width: S.sm),
                                  const Icon(Icons.arrow_forward_rounded, size: 20),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Glass rings around a white disc, with two chips that float gently.
class _Illustration extends StatelessWidget {
  const _Illustration({required this.page, required this.size, required this.float});
  final _Page page;
  final double size;
  final Animation<double> float;

  @override
  Widget build(BuildContext context) {
    Widget chip(IconData i) => Container(
      width: size * 0.24,
      height: size * 0.24,
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(size * 0.08),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Icon(i, color: page.color, size: size * 0.12),
    );
    return SizedBox(
      width: size,
      height: size,
      child: AnimatedBuilder(
        animation: float,
        builder: (_, _) {
          final a = math.sin(float.value * 2 * math.pi);
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.10), shape: BoxShape.circle),
              ),
              Container(
                width: size * 0.74,
                height: size * 0.74,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), shape: BoxShape.circle),
              ),
              Transform.scale(
                scale: 1 + 0.02 * a,
                child: Container(
                  width: size * 0.46,
                  height: size * 0.46,
                  decoration: const BoxDecoration(
                    color: C.surface,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 32, offset: Offset(0, 14))],
                  ),
                  child: Icon(page.icon, color: page.color, size: size * 0.21),
                ),
              ),
              Positioned(left: 0, top: size * 0.12 + 6 * a, child: chip(page.chips[0])),
              Positioned(right: 0, bottom: size * 0.1 - 6 * a, child: chip(page.chips[1])),
            ],
          );
        },
      ),
    );
  }
}
