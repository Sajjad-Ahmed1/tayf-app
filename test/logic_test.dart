import 'package:flutter_test/flutter_test.dart';
import 'package:tayf/models/level.dart';
import 'package:tayf/services/history_store.dart';
import 'package:tayf/services/monitor_service.dart';
import 'package:tayf/services/password_strength.dart';
import 'package:tayf/services/wifi_scan_service.dart';
import 'package:tayf/util/ar_format.dart';

void main() {
  group('Scoring', () {
    test('fast, low-latency connection scores good', () {
      final s = Scoring.score(300, 50, 15);
      expect(s, greaterThanOrEqualTo(90));
      expect(Scoring.levelFor(s), Level.good);
    });

    test('slow, laggy connection scores poor', () {
      final s = Scoring.score(2, 0.5, 250);
      expect(Scoring.levelFor(s), Level.poor);
    });

    test('failed latency does not crash and counts as zero', () {
      expect(Scoring.score(0, 0, -1), 0);
    });

    test('RSSI → bars follows the Figma spec', () {
      expect(Scoring.bars(-50), 4);
      expect(Scoring.bars(-60), 3);
      expect(Scoring.bars(-70), 2);
      expect(Scoring.bars(-78), 1);
      expect(Scoring.bars(-90), 0);
      expect(Scoring.signalWord(-52), 'قوية');
      expect(Scoring.signalWord(-66), 'متوسطة');
      expect(Scoring.signalWord(-81), 'ضعيفة');
    });
  });

  group('PasswordStrength', () {
    test('common password is flagged', () {
      final r = PasswordStrength.evaluate('password123');
      expect(r.strength, isNot(Strength.strong));
      expect(r.checks.any((c) => !c.pass && c.label.contains('شائعة')), isTrue);
    });

    test('all-digit router label looks factory default', () {
      final r = PasswordStrength.evaluate('48213907');
      expect(r.strength, Strength.factoryDefault);
      expect(r.meter, 1);
    });

    test('long mixed password is strong', () {
      final r = PasswordStrength.evaluate('Tz!9-qLm#Vr7-Kp2');
      expect(r.strength, Strength.strong);
      expect(r.meter, 4);
      expect(r.checks.every((c) => c.pass), isTrue);
    });

    test('8 letters+digits is weak with a short-length warning', () {
      final r = PasswordStrength.evaluate('Ahmed2024');
      expect(r.strength, isNot(Strength.strong));
      expect(r.checks.first.pass, isFalse);
    });
  });

  group('ArFormat', () {
    final now = DateTime(2026, 12, 4, 21, 0);
    test('relative day labels', () {
      expect(ArFormat.relativeDayTime(DateTime(2026, 12, 4, 9, 12), now: now), 'اليوم · 9:12 ص');
      expect(ArFormat.relativeDayTime(DateTime(2026, 12, 3, 22, 40), now: now), 'أمس · 10:40 م');
      expect(ArFormat.relativeDayTime(DateTime(2026, 12, 2, 20, 55), now: now), 'الأربعاء · 8:55 م');
    });
    test('Iraqi month names', () {
      expect(ArFormat.dayMonth(DateTime(2026, 12, 4)), '4 كانون الأول');
      expect(ArFormat.dayMonth(DateTime(2026, 11, 28)), '28 تشرين الثاني');
    });
    test('ago', () {
      expect(ArFormat.ago(now.subtract(const Duration(minutes: 2)), now: now), 'قبل دقيقتين');
      expect(ArFormat.ago(now.subtract(const Duration(minutes: 5)), now: now), 'قبل 5 دقائق');
      expect(ArFormat.ago(now.subtract(const Duration(seconds: 10)), now: now), 'الآن');
    });
  });

  group('Wi‑Fi', () {
    test('frequency → channel and band', () {
      expect(const NearbyNetwork('a', '', -50, 2437, '[WPA2-PSK-CCMP]').channel, 6);
      expect(const NearbyNetwork('a', '', -50, 5180, '[WPA2-PSK-CCMP]').channel, 36);
      expect(const NearbyNetwork('a', '', -50, 5180, '').band, '5 GHz');
    });
    test('security detection', () {
      expect(const NearbyNetwork('a', '', -50, 2412, '[WPA2-SAE-CCMP][ESS]').security, 'WPA3');
      expect(const NearbyNetwork('a', '', -50, 2412, '[WPA2-PSK-CCMP][ESS]').security, 'WPA2');
      expect(const NearbyNetwork('a', '', -50, 2412, '[ESS]').security, 'OPEN');
      expect(const NearbyNetwork('a', '', -50, 2412, '[ESS]').secured, isFalse);
    });
    test('2.4 GHz overlap counts neighbours within 4 channels', () {
      const me = NearbyNetwork('me', '', -50, 2437, ''); // CH 6
      final all = [
        me,
        const NearbyNetwork('a', '', -60, 2437, ''), // CH 6
        const NearbyNetwork('b', '', -60, 2447, ''), // CH 8 overlaps
        const NearbyNetwork('c', '', -60, 2462, ''), // CH 11 no
        const NearbyNetwork('d', '', -60, 5180, ''), // 5 GHz no
      ];
      expect(channelCrowd(me, all), 2);
    });
  });

  group('Monitor', () {
    test('hour buckets and stability', () {
      final m = MonitorService();
      final now = DateTime.now();
      m.samples.addAll([
        ProbeSample(now.subtract(const Duration(minutes: 1)), 20),
        ProbeSample(now.subtract(const Duration(minutes: 2)), -1),
        ProbeSample(now.subtract(const Duration(minutes: 3)), 25),
        ProbeSample(now.subtract(const Duration(minutes: 4)), 22),
      ]);
      expect(m.stability(), 0.75);
      final h = m.hours(now: now);
      expect(h.length, 24);
      expect(h.fold<int>(0, (a, b) => a + b.total), 4);
    });
  });

  test('TestRecord round-trips through JSON', () {
    final r = TestRecord(DateTime(2026, 12, 4, 9, 12), 312.4, 48.6, 18, 'Home_5G');
    final back = TestRecord.fromJson(r.toJson());
    expect(back.downloadMbps, 312.4);
    expect(back.ssid, 'Home_5G');
    expect(back.level, Level.good);
  });
}
