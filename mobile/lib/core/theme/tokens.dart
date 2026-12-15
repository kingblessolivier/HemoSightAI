// Design tokens (docs/06_mobile_system_design.md, section 8). Every colour, radius and
// spacing value used by the app comes from here; screens never hard-code their own.
import 'package:flutter/material.dart';

abstract final class C {
  // brand
  static const ink = Color(0xFF0B1B3F);
  static const brand = Color(0xFF2448E6);
  static const brandDeep = Color(0xFF13277F);
  static const brandSoft = Color(0xFFE9EEFE);
  static const accent = Color(0xFFE8445A);
  // surfaces and text
  static const bg = Color(0xFFF4F6FB);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFE3E8F2);
  static const text2 = Color(0xFF5A6478);
  static const muted = Color(0xFF8B94A7);
  // status (text colours meet 4.5:1 on their background)
  static const refer = Color(0xFFC92F3F);
  static const referBg = Color(0xFFFDEDEE);
  static const ok = Color(0xFF0E7C4A);
  static const okBg = Color(0xFFE7F6EE);
  static const warn = Color(0xFFA15C00);
  static const warnBg = Color(0xFFFFF5E0);

  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2B50F0), brandDeep],
  );
}

abstract final class S {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 20.0, xxl = 24.0, xxxl = 32.0;
  static const page = EdgeInsets.symmetric(horizontal: 20);
}

abstract final class R {
  static const control = 14.0, card = 20.0, hero = 28.0;
  static BorderRadius get controlR => BorderRadius.circular(control);
  static BorderRadius get cardR => BorderRadius.circular(card);
  static BorderRadius get heroR => BorderRadius.circular(hero);
}

abstract final class Shadows {
  static const card = [BoxShadow(color: Color(0x0F0B1B3F), blurRadius: 24, offset: Offset(0, 8))];
  static const hero = [BoxShadow(color: Color(0x332448E6), blurRadius: 32, offset: Offset(0, 14))];
}
