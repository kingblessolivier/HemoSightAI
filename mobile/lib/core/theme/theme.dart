import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

const _font = 'Manrope';

ThemeData buildTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: C.brand,
    onPrimary: Colors.white,
    primaryContainer: C.brandSoft,
    onPrimaryContainer: C.brandDeep,
    secondary: C.ink,
    onSecondary: Colors.white,
    error: C.refer,
    onError: Colors.white,
    surface: C.surface,
    onSurface: C.ink,
    onSurfaceVariant: C.text2,
    outline: C.line,
    outlineVariant: C.line,
  );
  const text = TextTheme(
    displaySmall: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.8, height: 1.15, color: C.ink),
    headlineSmall: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1.2, color: C.ink),
    titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: C.ink),
    titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.ink),
    titleSmall: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.ink),
    bodyLarge: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, height: 1.45, color: C.ink),
    bodyMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, height: 1.45, color: C.text2),
    bodySmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, height: 1.4, color: C.muted),
    labelLarge: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: 0.1),
    labelMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.text2),
    labelSmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: C.muted),
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: _font, textTheme: text);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: C.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: C.ink,
      titleTextStyle: TextStyle(fontFamily: _font, fontSize: 20, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -0.3),
      systemOverlayStyle: SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(58),
        backgroundColor: C.brand,
        foregroundColor: Colors.white,
        disabledBackgroundColor: C.line,
        textStyle: const TextStyle(fontFamily: _font, fontSize: 17, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: R.controlR),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        foregroundColor: C.ink,
        side: const BorderSide(color: C.line, width: 1.5),
        textStyle: const TextStyle(fontFamily: _font, fontSize: 17, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: R.controlR),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: C.brand,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontFamily: _font, fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      hintStyle: const TextStyle(color: C.muted, fontWeight: FontWeight.w500),
      labelStyle: const TextStyle(color: C.text2, fontWeight: FontWeight.w600),
      border: OutlineInputBorder(
        borderRadius: R.controlR,
        borderSide: const BorderSide(color: C.line, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: R.controlR,
        borderSide: const BorderSide(color: C.line, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: R.controlR,
        borderSide: const BorderSide(color: C.brand, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: R.controlR,
        borderSide: const BorderSide(color: C.refer, width: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: C.brandSoft,
      indicatorShape: const StadiumBorder(),
      height: 84,
      elevation: 0,
      shadowColor: const Color(0x140B1B3F),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(fontFamily: _font, fontSize: 14, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600, color: s.contains(WidgetState.selected) ? C.brand : C.text2),
      ),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? C.brand : C.text2, size: 26)),
    ),
    dividerTheme: const DividerThemeData(color: C.line, thickness: 1, space: 1),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: C.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.hero))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: C.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: R.cardR),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.ink,
      contentTextStyle: const TextStyle(fontFamily: _font, color: Colors.white, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: R.controlR),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: C.surface,
      selectedColor: C.brandSoft,
      side: const BorderSide(color: C.line),
      labelStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w600, fontSize: 15, color: C.ink),
      secondaryLabelStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w700, fontSize: 15, color: C.brand),
      iconTheme: const IconThemeData(size: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: C.surface,
        selectedBackgroundColor: C.brandSoft,
        selectedForegroundColor: C.brand,
        foregroundColor: C.text2,
        side: const BorderSide(color: C.line),
        textStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeSlidePageTransitionsBuilder(), TargetPlatform.iOS: FadeSlidePageTransitionsBuilder()},
    ),
  );
}

/// New pages slide in a short way from the right while fading in; the page underneath
/// drifts left and dims slightly. Short distances keep it calm on low-end phones.
class FadeSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeSlidePageTransitionsBuilder();

  @override
  Duration get transitionDuration => M.med;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final inCurve = CurvedAnimation(parent: animation, curve: M.emphasized, reverseCurve: Curves.easeInCubic);
    final outCurve = CurvedAnimation(parent: secondaryAnimation, curve: M.emphasized);
    return SlideTransition(
      position: Tween(begin: Offset.zero, end: const Offset(-0.08, 0)).animate(outCurve),
      child: FadeTransition(
        opacity: Tween(begin: 1.0, end: 0.6).animate(outCurve),
        child: SlideTransition(
          position: Tween(begin: const Offset(0.12, 0), end: Offset.zero).animate(inCurve),
          child: FadeTransition(opacity: inCurve, child: child),
        ),
      ),
    );
  }
}
