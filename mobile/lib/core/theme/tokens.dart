// Design tokens (docs/06_mobile_system_design.md, section 8). Every colour, radius,
// spacing and motion value used by the app comes from here; screens never hard-code
// their own. Brand colours are sampled from the logo (branding/).
import 'package:flutter/material.dart';

abstract final class C {
  // brand (from the logo gradient)
  static const ink = Color(0xFF0A1640);
  static const brand = Color(0xFF2647FF);
  static const brandBright = Color(0xFF5373FF);
  static const brandDeep = Color(0xFF0B1D8C);
  static const brandNight = Color(0xFF061159); // splash background
  static const brandSoft = Color(0xFFE6EBFF);
  static const accent = Color(0xFFF84857); // the coral eyelid in the logo
  static const violet = Color(0xFF6E4BFF);
  static const violetSoft = Color(0xFFEEE9FF);
  // surfaces and text
  static const bg = Color(0xFFF2F4FA);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFE2E7F2);
  static const text2 = Color(0xFF545F78);
  static const muted = Color(0xFF8A93A8);
  static const onDark2 = Color(0xCCFFFFFF); // secondary text on brand surfaces
  // status (text colours meet 4.5:1 on white and on their soft background)
  static const refer = Color(0xFFD12339);
  static const referBg = Color(0xFFFFE9EC);
  static const ok = Color(0xFF0E7C4A);
  static const okBg = Color(0xFFE2F6EC);
  static const warn = Color(0xFFA15C00);
  static const warnBg = Color(0xFFFFF0D9);

  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandBright, brand, brandDeep],
    stops: [0, 0.45, 1],
  );
  static const referGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF5B6E), Color(0xFFD12339), Color(0xFF9E1428)],
    stops: [0, 0.55, 1],
  );
  static const okGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF25C784), Color(0xFF0E9A5C), Color(0xFF07683D)],
    stops: [0, 0.55, 1],
  );
  static const warnGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFB648), Color(0xFFF08A00)]);
  static const violetGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF9277FF), Color(0xFF5B36F0)]);
}

abstract final class S {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 20.0, xxl = 24.0, xxxl = 32.0;
  static const page = EdgeInsets.symmetric(horizontal: 20);
}

abstract final class R {
  static const control = 16.0, card = 22.0, hero = 30.0;
  static BorderRadius get controlR => BorderRadius.circular(control);
  static BorderRadius get cardR => BorderRadius.circular(card);
  static BorderRadius get heroR => BorderRadius.circular(hero);
}

abstract final class Shadows {
  static const card = [BoxShadow(color: Color(0x120A1640), blurRadius: 24, offset: Offset(0, 8))];
  static const hero = [BoxShadow(color: Color(0x402647FF), blurRadius: 32, offset: Offset(0, 14))];
  static List<BoxShadow> glow(Color c) => [BoxShadow(color: c.withValues(alpha: 0.35), blurRadius: 28, offset: const Offset(0, 12))];
}

/// Motion: one set of durations and curves for the whole app.
abstract final class M {
  static const fast = Duration(milliseconds: 180);
  static const med = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 560);
  static const curve = Curves.easeOutCubic;
  static const emphasized = Cubic(0.2, 0, 0, 1);
}
