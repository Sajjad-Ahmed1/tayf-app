import 'dart:math';
import 'package:flutter/widgets.dart';
import '../theme/np_colors.dart';

/// The judgment the whole app is built around. Color is never shown alone:
/// every level also has a word.
enum Level { good, fair, poor, offline, unknown }

class LevelPalette {
  final Color solid, surface, text;
  const LevelPalette(this.solid, this.surface, this.text);
}

extension LevelX on Level {
  LevelPalette palette(BuildContext context) {
    final c = context.np;
    switch (this) {
      case Level.good:
        return LevelPalette(c.good, c.goodSurface, c.goodText);
      case Level.fair:
        return LevelPalette(c.fair, c.fairSurface, c.fairText);
      case Level.poor:
        return LevelPalette(c.poor, c.poorSurface, c.poorText);
      case Level.offline:
      case Level.unknown:
        return LevelPalette(c.offline, c.offlineSurface, c.offlineText);
    }
  }

  String get word {
    switch (this) {
      case Level.good:
        return 'ممتاز';
      case Level.fair:
        return 'مقبول';
      case Level.poor:
        return 'ضعيف';
      case Level.offline:
        return 'غير متصل';
      case Level.unknown:
        return 'لم يُقَس';
    }
  }
}

/// Turns raw measurements into a 0–100 score and plain-language verdicts.
class Scoring {
  static double _clamp01(double v) => v.isNaN ? 0 : v.clamp(0.0, 1.0);

  /// Log-scaled so 300 Mbps down / 100 Mbps up ≈ full marks; latency 15 ms ≈ full.
  static int score(double downMbps, double upMbps, int latencyMs) {
    final d = _clamp01(log(downMbps + 1) / log(301));
    final u = _clamp01(log(upMbps + 1) / log(101));
    final l = latencyMs < 0 ? 0.0 : _clamp01(1 - (latencyMs - 15) / 185);
    return (100 * (0.5 * d + 0.2 * u + 0.3 * l)).round();
  }

  static Level levelFor(int score) {
    if (score >= 75) return Level.good;
    if (score >= 45) return Level.fair;
    return Level.poor;
  }

  static Level downloadLevel(double mbps) {
    if (mbps >= 100) return Level.good;
    if (mbps >= 25) return Level.fair;
    return Level.poor;
  }

  static String downloadMeaning(double mbps) {
    if (mbps >= 100) return 'ممتاز لبث 4K على عدة أجهزة';
    if (mbps >= 25) return 'كافٍ لبث HD ومكالمات الفيديو';
    if (mbps >= 5) return 'مناسب للتصفح والبث العادي';
    return 'بطيء — قد تتقطع المقاطع';
  }

  static String uploadMeaning(double mbps) {
    if (mbps >= 20) return 'كافٍ لمكالمات الفيديو والرفع السحابي';
    if (mbps >= 5) return 'مناسب لمكالمات الفيديو';
    return 'ضعيف للرفع والمكالمات';
  }

  static String headline(Level l) {
    switch (l) {
      case Level.good:
        return 'اتصالك ممتاز الآن';
      case Level.fair:
        return 'اتصالك مقبول الآن';
      case Level.poor:
        return 'اتصالك ضعيف الآن';
      case Level.offline:
        return 'لا يوجد اتصال بالإنترنت';
      case Level.unknown:
        return 'لم نقِس اتصالك بعد';
    }
  }

  static String meaning(Level l) {
    switch (l) {
      case Level.good:
        return 'مناسب لبث 4K ومكالمات الفيديو والألعاب على عدة أجهزة.';
      case Level.fair:
        return 'يكفي للتصفح والبث بجودة HD، وقد تلاحظ بطئاً مع عدة أجهزة.';
      case Level.poor:
        return 'قد تتقطع مكالمات الفيديو والبث. شخّص المشكلة لنعرف السبب.';
      case Level.offline:
        return 'جهازك لا يصل إلى الإنترنت الآن. شخّص المشكلة لنعرف أين الخلل.';
      case Level.unknown:
        return 'اختبار سريع لمدة 15 ثانية تقريباً يكفي لنحكم على جودة اتصالك.';
    }
  }

  /// RSSI → 0..4 bars (mapping from the Figma "Signal bars" spec).
  static int bars(int rssi) {
    if (rssi >= -55) return 4;
    if (rssi >= -65) return 3;
    if (rssi >= -72) return 2;
    if (rssi >= -80) return 1;
    return 0;
  }

  static Level signalLevel(int rssi) {
    final b = bars(rssi);
    if (b >= 3) return Level.good;
    if (b == 2) return Level.fair;
    return Level.poor;
  }

  static String signalWord(int rssi) {
    switch (signalLevel(rssi)) {
      case Level.good:
        return 'قوية';
      case Level.fair:
        return 'متوسطة';
      default:
        return 'ضعيفة';
    }
  }

  /// Fraction of a horizontal signal meter: −100 dBm → 0, −30 dBm → 1.
  static double signalFraction(int rssi) => _clamp01((rssi + 100) / 70);
}
