// Design tokens (docs/06_mobile_system_design.md, section 8; decision D26). Every colour,
// radius, spacing and motion value used by the app comes from here.
//
// Style: one deep brand colour for headers (with a faint pattern and a curved edge),
// white bordered cards, outline icons in the brand colour, large plain text. Red and
// green appear only for the screening result.
import 'package:flutter/material.dart';

abstract final class C {
  // brand (from the logo)
  static const ink = Color(0xFF0B1B3F);
  static const brand = Color(0xFF2346E0); // buttons, icons, links
  static const brandDeep = Color(0xFF0D2785); // headers
  static const brandNight = Color(0xFF061159); // launch screen, crop screen
  static const brandBright = Color(0xFF4F6CFF);
  static const brandSoft = Color(0xFFE9EDFC); // selected pills, icon circles
  static const accent = Color(0xFFF84857); // coral of the logo; crop corners only
  // surfaces and text
  static const bg = Color(0xFFF5F6FA);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFE3E7EF);
  static const text2 = Color(0xFF545F78);
  static const muted = Color(0xFF8A93A8);
  static const onDark2 = Color(0xD9FFFFFF); // secondary text on the brand header
  // status (text colours meet 4.5:1 on white and on their soft background)
  static const refer = Color(0xFFC62839);
  static const referBg = Color(0xFFFDECEE);
  static const ok = Color(0xFF0E7C4A);
  static const okBg = Color(0xFFE6F5ED);
  static const warn = Color(0xFFA15C00);
  static const warnBg = Color(0xFFFFF3E0);

  /// Logo tile and splash only.
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandBright, brand, brandDeep],
    stops: [0, 0.45, 1],
  );
}

abstract final class S {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 20.0, xxl = 24.0, xxxl = 32.0;
  static const page = EdgeInsets.symmetric(horizontal: 16);
}

abstract final class R {
  static const control = 18.0, card = 24.0, hero = 30.0;
  static BorderRadius get controlR => BorderRadius.circular(control);
  static BorderRadius get cardR => BorderRadius.circular(card);
  static BorderRadius get heroR => BorderRadius.circular(hero);
}

abstract final class Shadows {
  static const card = [BoxShadow(color: Color(0x0D0B1B3F), blurRadius: 20, offset: Offset(0, 6))];
  static const hero = [BoxShadow(color: Color(0x332346E0), blurRadius: 28, offset: Offset(0, 12))];
}

/// Motion: one set of durations and curves for the whole app.
abstract final class M {
  static const fast = Duration(milliseconds: 180);
  static const med = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 560);
  static const curve = Curves.easeOutCubic;
  static const emphasized = Cubic(0.2, 0, 0, 1);
}
