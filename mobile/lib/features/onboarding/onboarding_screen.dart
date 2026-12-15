import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';

class _Page {
  const _Page(this.icon, this.title, this.body, this.color, this.bg, this.chips);
  final IconData icon;
  final String title, body;
  final Color color, bg;
  final List<IconData> chips;
}

const _pages = [
  _Page(Icons.remove_red_eye_rounded, 'ob1_title', 'ob1_body', C.brand, C.brandSoft, [Icons.child_care_rounded, Icons.photo_camera_rounded]),
  _Page(Icons.wb_sunny_rounded, 'ob2_title', 'ob2_body', C.warn, C.warnBg, [Icons.flash_off_rounded, Icons.touch_app_rounded]),
  _Page(Icons.lock_rounded, 'ob3_title', 'ob3_body', C.ok, C.okBg, [Icons.wifi_off_rounded, Icons.no_photography_rounded]),
  _Page(Icons.bloodtype_rounded, 'ob4_title', 'ob4_body', C.refer, C.referBg, [Icons.local_hospital_rounded, Icons.science_rounded]),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _ctrl = PageController();
  int _i = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _next() {
    if (_i < _pages.length - 1) {
      _ctrl.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    } else {
      context.app.finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final last = _i == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(S.xl, S.md, S.md, 0),
            child: Row(children: [
              const Logo(size: 36),
              const SizedBox(width: S.sm),
              Text('HemoSight', style: tt.titleMedium),
              const Spacer(),
              const LangToggle(),
              if (!last) TextButton(onPressed: () => context.app.finishOnboarding(), child: Text(context.t('skip'))),
            ]),
          ),
          Expanded(
            child: PageView.builder(
              controller: _ctrl,
              itemCount: _pages.length,
              onPageChanged: (i) => setState(() => _i = i),
              itemBuilder: (context, i) => _PageView(page: _pages[i]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(S.xl, 0, S.xl, S.xl),
            child: Column(children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_pages.length, (i) {
                  final on = i == _i;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: on ? 28 : 8,
                    height: 8,
                    decoration: BoxDecoration(color: on ? C.brand : C.line, borderRadius: BorderRadius.circular(8)),
                  );
                }),
              ),
              const SizedBox(height: S.xxl),
              FilledButton(
                onPressed: _next,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(context.t(last ? 'get_started' : 'next')),
                  const SizedBox(width: S.sm),
                  const Icon(Icons.arrow_forward_rounded, size: 20),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _PageView extends StatelessWidget {
  const _PageView({required this.page});
  final _Page page;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return LayoutBuilder(builder: (context, c) {
      final art = (c.maxHeight * 0.48).clamp(180.0, 300.0);
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: S.xxl),
        child: Column(children: [
          SizedBox(height: c.maxHeight * 0.06),
          _Illustration(page: page, size: art),
          const SizedBox(height: S.xxxl),
          Text(context.t(page.title), style: tt.displaySmall?.copyWith(fontSize: 28), textAlign: TextAlign.center),
          const SizedBox(height: S.md),
          Text(context.t(page.body), style: tt.bodyLarge?.copyWith(color: C.text2), textAlign: TextAlign.center),
        ]),
      );
    });
  }
}

/// Layered circles with the main icon and two orbiting chips: a clean, asset-free illustration.
class _Illustration extends StatelessWidget {
  const _Illustration({required this.page, required this.size});
  final _Page page;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget chip(IconData i) => Container(
          width: size * 0.22,
          height: size * 0.22,
          decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(size * 0.07), boxShadow: Shadows.card),
          child: Icon(i, color: page.color, size: size * 0.11),
        );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        Container(width: size, height: size, decoration: BoxDecoration(color: page.bg, shape: BoxShape.circle)),
        Container(
          width: size * 0.7,
          height: size * 0.7,
          decoration: BoxDecoration(color: page.bg, shape: BoxShape.circle, border: Border.all(color: C.surface, width: 6)),
        ),
        Container(
          width: size * 0.44,
          height: size * 0.44,
          decoration: BoxDecoration(
            color: page.color,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: page.color.withValues(alpha: 0.35), blurRadius: 30, offset: const Offset(0, 12))],
          ),
          child: Icon(page.icon, color: Colors.white, size: size * 0.2),
        ),
        Positioned(left: size * 0.02, top: size * 0.16, child: chip(page.chips[0])),
        Positioned(right: size * 0.02, bottom: size * 0.14, child: chip(page.chips[1])),
      ]),
    );
  }
}
