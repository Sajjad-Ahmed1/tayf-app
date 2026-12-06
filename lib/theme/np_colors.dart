import 'package:flutter/material.dart';

/// Tayf semantic color system, mirrored from the Figma design system
/// (collection "NP / Color", modes Light & Dark). Use semantic names only.
@immutable
class NpColors extends ThemeExtension<NpColors> {
  final Color bgCanvas;
  final Color bgSurface;
  final Color bgSurfaceRaised;
  final Color bgSubtle;
  final Color bgInverse;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textOnAccent;
  final Color textInverse;
  final Color textAccent;
  final Color border;
  final Color borderStrong;
  final Color accent;
  final Color accentPressed;
  final Color accentSubtle;
  final Color good, goodSurface, goodText;
  final Color fair, fairSurface, fairText;
  final Color poor, poorSurface, poorText;
  final Color offline, offlineSurface, offlineText;
  final Color dataDownload, dataUpload, dataLatency, track;

  const NpColors({
    required this.bgCanvas,
    required this.bgSurface,
    required this.bgSurfaceRaised,
    required this.bgSubtle,
    required this.bgInverse,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textOnAccent,
    required this.textInverse,
    required this.textAccent,
    required this.border,
    required this.borderStrong,
    required this.accent,
    required this.accentPressed,
    required this.accentSubtle,
    required this.good,
    required this.goodSurface,
    required this.goodText,
    required this.fair,
    required this.fairSurface,
    required this.fairText,
    required this.poor,
    required this.poorSurface,
    required this.poorText,
    required this.offline,
    required this.offlineSurface,
    required this.offlineText,
    required this.dataDownload,
    required this.dataUpload,
    required this.dataLatency,
    required this.track,
  });

  static const light = NpColors(
    bgCanvas: Color(0xFFF4F3EF),
    bgSurface: Color(0xFFFFFFFF),
    bgSurfaceRaised: Color(0xFFFFFFFF),
    bgSubtle: Color(0xFFE9E7E1),
    bgInverse: Color(0xFF161613),
    textPrimary: Color(0xFF161613),
    textSecondary: Color(0xFF5A574F),
    textTertiary: Color(0xFF77736A),
    textOnAccent: Color(0xFFFFFFFF),
    textInverse: Color(0xFFFFFFFF),
    textAccent: Color(0xFF5A3FE0),
    border: Color(0xFFD9D6CE),
    borderStrong: Color(0xFFBDB9AF),
    accent: Color(0xFF6D54F0),
    accentPressed: Color(0xFF4830BA),
    accentSubtle: Color(0xFFF1EFFF),
    good: Color(0xFF1F9D6B),
    goodSurface: Color(0xFFE8F7EF),
    goodText: Color(0xFF168057),
    fair: Color(0xFFD98A0B),
    fairSurface: Color(0xFFFDF4E3),
    fairText: Color(0xFFA8690A),
    poor: Color(0xFFD93F3F),
    poorSurface: Color(0xFFFDECEC),
    poorText: Color(0xFFB32E2E),
    offline: Color(0xFF9A968C),
    offlineSurface: Color(0xFFE9E7E1),
    offlineText: Color(0xFF5A574F),
    dataDownload: Color(0xFF6D54F0),
    dataUpload: Color(0xFF0E9AA7),
    dataLatency: Color(0xFF3B82C4),
    track: Color(0xFFE9E7E1),
  );

  static const dark = NpColors(
    bgCanvas: Color(0xFF0E0E0C),
    bgSurface: Color(0xFF161613),
    bgSurfaceRaised: Color(0xFF1F1E1B),
    bgSubtle: Color(0xFF2A2925),
    bgInverse: Color(0xFFF4F3EF),
    textPrimary: Color(0xFFF4F3EF),
    textSecondary: Color(0xFFBDB9AF),
    textTertiary: Color(0xFF9A968C),
    textOnAccent: Color(0xFFFFFFFF),
    textInverse: Color(0xFF161613),
    textAccent: Color(0xFFA898FF),
    border: Color(0xFF2A2925),
    borderStrong: Color(0xFF403E38),
    accent: Color(0xFF6D54F0),
    accentPressed: Color(0xFF5A3FE0),
    accentSubtle: Color(0xFF221A55),
    good: Color(0xFF3CBF84),
    goodSurface: Color(0xFF0F3326),
    goodText: Color(0xFF3CBF84),
    fair: Color(0xFFF0A929),
    fairSurface: Color(0xFF3D2A08),
    fairText: Color(0xFFF0A929),
    poor: Color(0xFFEE6464),
    poorSurface: Color(0xFF421717),
    poorText: Color(0xFFEE6464),
    offline: Color(0xFF77736A),
    offlineSurface: Color(0xFF2A2925),
    offlineText: Color(0xFF9A968C),
    dataDownload: Color(0xFF8A74FA),
    dataUpload: Color(0xFF2BB8C4),
    dataLatency: Color(0xFF5A9EE0),
    track: Color(0xFF2A2925),
  );

  @override
  NpColors copyWith() => this;

  @override
  NpColors lerp(ThemeExtension<NpColors>? other, double t) {
    if (other is! NpColors) return this;
    Color m(Color a, Color b) => Color.lerp(a, b, t)!;
    return NpColors(
      bgCanvas: m(bgCanvas, other.bgCanvas),
      bgSurface: m(bgSurface, other.bgSurface),
      bgSurfaceRaised: m(bgSurfaceRaised, other.bgSurfaceRaised),
      bgSubtle: m(bgSubtle, other.bgSubtle),
      bgInverse: m(bgInverse, other.bgInverse),
      textPrimary: m(textPrimary, other.textPrimary),
      textSecondary: m(textSecondary, other.textSecondary),
      textTertiary: m(textTertiary, other.textTertiary),
      textOnAccent: m(textOnAccent, other.textOnAccent),
      textInverse: m(textInverse, other.textInverse),
      textAccent: m(textAccent, other.textAccent),
      border: m(border, other.border),
      borderStrong: m(borderStrong, other.borderStrong),
      accent: m(accent, other.accent),
      accentPressed: m(accentPressed, other.accentPressed),
      accentSubtle: m(accentSubtle, other.accentSubtle),
      good: m(good, other.good),
      goodSurface: m(goodSurface, other.goodSurface),
      goodText: m(goodText, other.goodText),
      fair: m(fair, other.fair),
      fairSurface: m(fairSurface, other.fairSurface),
      fairText: m(fairText, other.fairText),
      poor: m(poor, other.poor),
      poorSurface: m(poorSurface, other.poorSurface),
      poorText: m(poorText, other.poorText),
      offline: m(offline, other.offline),
      offlineSurface: m(offlineSurface, other.offlineSurface),
      offlineText: m(offlineText, other.offlineText),
      dataDownload: m(dataDownload, other.dataDownload),
      dataUpload: m(dataUpload, other.dataUpload),
      dataLatency: m(dataLatency, other.dataLatency),
      track: m(track, other.track),
    );
  }
}

/// Convenience accessor: `context.np`
extension NpColorsX on BuildContext {
  NpColors get np => Theme.of(this).extension<NpColors>()!;
}
