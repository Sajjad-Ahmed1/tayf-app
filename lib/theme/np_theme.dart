import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'np_colors.dart';

/// Tayf type ramp, mirrored from the Figma text styles (NP/…).
/// Readex Pro for UI text, Geist Mono for every number.
class T {
  static TextStyle _r(double size, FontWeight w, double lh, Color c, {double ls = 0}) =>
      GoogleFonts.readexPro(fontSize: size, fontWeight: w, height: lh / size, color: c, letterSpacing: ls);
  // Geist Mono has no Arabic glyphs: fall back to Readex Pro for words like
  // "دقائق" or "معدلك" that appear inside mono strings.
  static TextStyle _m(double size, FontWeight w, double lh, Color c, {double ls = 0}) =>
      GoogleFonts.geistMono(fontSize: size, fontWeight: w, height: lh / size, color: c, letterSpacing: ls)
          .copyWith(fontFamilyFallback: [GoogleFonts.readexPro(fontWeight: w).fontFamily!]);

  // Readex Pro
  static TextStyle titleL(Color c) => _r(24, FontWeight.w600, 34, c);
  static TextStyle titleS(Color c) => _r(17, FontWeight.w600, 26, c);
  static TextStyle bodyM(Color c) => _r(14, FontWeight.w400, 22, c);
  static TextStyle bodyS(Color c) => _r(13, FontWeight.w400, 20, c);
  static TextStyle labelM(Color c) => _r(14, FontWeight.w500, 20, c);
  static TextStyle labelS(Color c) => _r(12, FontWeight.w500, 16, c);
  static TextStyle overline(Color c) => _r(11, FontWeight.w500, 14, c, ls: 0.44);

  // Geist Mono
  static TextStyle metricXL(Color c) => _m(56, FontWeight.w600, 60, c, ls: -1.12);
  static TextStyle metricL(Color c) => _m(32, FontWeight.w600, 36, c, ls: -0.32);
  static TextStyle metricS(Color c) => _m(14, FontWeight.w500, 18, c);
  static TextStyle monoCaption(Color c) => _m(12, FontWeight.w400, 16, c);
}

/// Elevation tokens (NP/Elevation/1 and /2).
class Elev {
  static const e1 = [
    BoxShadow(color: Color(0x0F171712), offset: Offset(0, 1), blurRadius: 2),
    BoxShadow(color: Color(0x0D171712), offset: Offset(0, 4), blurRadius: 12, spreadRadius: -2),
  ];
}

/// Builds the Tayf ThemeData for light & dark, wiring the NpColors extension.
class NpTheme {
  static ThemeData light() => _base(NpColors.light, Brightness.light);
  static ThemeData dark() => _base(NpColors.dark, Brightness.dark);

  static ThemeData _base(NpColors c, Brightness b) {
    final text = GoogleFonts.readexProTextTheme(
      b == Brightness.dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
    ).apply(bodyColor: c.textPrimary, displayColor: c.textPrimary);

    return ThemeData(
      useMaterial3: true,
      brightness: b,
      scaffoldBackgroundColor: c.bgCanvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: c.accent,
        brightness: b,
        primary: c.accent,
        surface: c.bgSurface,
      ),
      textTheme: text,
      extensions: [c],
      dividerColor: c.border,
      splashFactory: InkSparkle.splashFactory,
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.bgSurfaceRaised,
        showDragHandle: true,
        dragHandleColor: c.borderStrong,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.bgInverse,
        contentTextStyle: T.bodyS(c.textInverse),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
    );
  }
}
