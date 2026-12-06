// Renders the real app screens with realistic demo data, at phone size, for
// visual QA and the Google Play listing.
//
//   flutter test --update-goldens screenshots/screenshots_test.dart
//
// Output: screenshots/out/*.png (1080×2400). Not part of the normal test run.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tayf/main.dart';
import 'package:tayf/models/level.dart';
import 'package:tayf/widgets/np_widgets.dart';
import 'package:tayf/screens/nearby_screen.dart';
import 'package:tayf/screens/security_screen.dart';
import 'package:tayf/services/app_state.dart';
import 'package:tayf/services/diagnostics_service.dart';
import 'package:tayf/services/history_store.dart';
import 'package:tayf/services/monitor_service.dart';
import 'package:tayf/services/network_service.dart';
import 'package:tayf/services/wifi_scan_service.dart';
import 'package:tayf/theme/np_theme.dart';

void seedDemo() {
  final s = AppState.I;
  // ignore: invalid_use_of_visible_for_testing_member
  s.frozen = true;
  final now = DateTime.now();

  s.network = const NetworkInfoData(ssid: 'Home_5G', gatewayIp: '192.168.1.1', onWifi: true, online: true);
  s.locationGranted = true;

  const home = NearbyNetwork('Home_5G', 'aa', -52, 5180, '[WPA2-SAE-CCMP][ESS]');
  s.scan = const ScanOutcome(ScanStatus.ok, [
    home,
    NearbyNetwork('Ahmed-2.4', 'b', -66, 2437, '[WPA2-PSK-CCMP][ESS]'),
    NearbyNetwork('Zain_Fiber', 'c', -69, 2437, '[WPA2-PSK-CCMP][ESS]'),
    NearbyNetwork('Ali_Home', 'd', -74, 2442, '[WPA2-PSK-CCMP][ESS]'),
    NearbyNetwork('EarthLink-77', 'e', -77, 2432, '[WPA2-PSK-CCMP][ESS]'),
    NearbyNetwork('Cafe_Guest', 'f', -81, 2412, '[ESS]'),
    NearbyNetwork('TP-Link_3F2A', 'g', -84, 2462, '[WPA-PSK-TKIP][ESS]'),
  ]);
  s.scannedAt = now.subtract(const Duration(minutes: 2));

  // A week of speed tests with one sharp dip.
  final hist = <TestRecord>[];
  final downs = [312.0, 296, 281, 318, 96, 304, 289, 275, 301, 11, 287, 309, 294, 263];
  for (var i = 0; i < downs.length; i++) {
    final at = now.subtract(Duration(hours: i * 12 + 1, minutes: 48));
    final d = downs[i].toDouble();
    hist.add(TestRecord(at, d, d < 20 ? 2.1 : (d < 100 ? 21 : 48.6), d < 20 ? 140 : 18, i == 9 ? 'Home_2.4G' : 'Home_5G'));
  }
  s.history = hist;

  // 24 h of probes: steady, with two short outages around 9 pm.
  final probes = <ProbeSample>[];
  for (var m = 24 * 60; m >= 0; m -= 6) {
    final at = now.subtract(Duration(minutes: m));
    var ms = 16 + (m * 7 % 9);
    final minsAgo = m;
    if (minsAgo > 40 && minsAgo < 58) ms = minsAgo % 2 == 0 ? -1 : 140;
    if (at.hour == 21 && at.minute < 12) ms = -1;
    probes.add(ProbeSample(at, ms));
  }
  s.monitor.samples
    ..clear()
    ..addAll(probes);

  s.diag = DiagReport(now.subtract(const Duration(minutes: 1)), true, 2, true, true, 18, -52, 36, 0, 0.0, [
    Insight(
      severity: Severity.info,
      title: 'القناة مزدحمة بشبكات الجيران',
      body: '5 شبكات قريبة تستخدم قناة متداخلة مع شبكة 2.4 GHz لديك. تغيير القناة من إعدادات الراوتر قد يحسّن الثبات.',
      evidence: 'CH 6 · 5 overlapping SSIDs',
      capability: Capability.manual,
      action: InsightAction.steps,
      actionLabel: 'اعرض الخطوات',
      steps: const ['افتح صفحة إعدادات الراوتر (192.168.1.1).', 'اختر قناة 1 أو 11.', 'احفظ الإعدادات.'],
      details: const {'gateway': '192.168.1.1 · 2 ms', 'DNS': 'ok', 'internet': 'ok · 18 ms', 'RSSI': '-52 dBm'},
    ),
    Insight(
      severity: Severity.warning,
      title: 'الإشارة ضعيفة في غرفة النوم',
      body: 'آخر اختبار من شبكة 2.4 GHz كان بإشارة ضعيفة، وهذا يفسّر الهبوط يوم الأربعاء.',
      evidence: 'RSSI −76 dBm · loss 3.8%',
      capability: Capability.manual,
      action: InsightAction.steps,
      actionLabel: 'كيف أحسّنها؟',
      steps: const ['اقترب من الراوتر.'],
    ),
  ]);
}

Widget wrap(Widget home, ThemeMode mode) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: NpTheme.light(),
      darkTheme: NpTheme.dark(),
      themeMode: mode,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    );

Future<void> settle(WidgetTester t) async {
  // Fonts & SVGs load asynchronously; give them real time, then finish animations.
  for (var i = 0; i < 4; i++) {
    await t.runAsync(() async {
      await GoogleFonts.pendingFonts();
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await t.pump(const Duration(milliseconds: 400));
  }
  await t.pump(const Duration(seconds: 2));
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(seedDemo);

  // Google Play feature graphic: 1024×500.
  testWidgets('feature graphic', (t) async {
    t.view.physicalSize = const Size(1024, 500);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const violet = Color(0xFF6D54F0);
    await t.pumpWidget(wrap(
      Builder(builder: (context) {
        return Material(
          key: const Key('fg'),
          child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF7A63F5), violet, Color(0xFF4B36C9)],
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 80),
          child: Row(children: [
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('طيف', style: GoogleFonts.readexPro(fontSize: 96, fontWeight: FontWeight.w600, color: Colors.white, height: 1.1)),
                const SizedBox(height: 12),
                Text('افهم شبكة الواي فاي في بيتك',
                    style: GoogleFonts.readexPro(fontSize: 34, fontWeight: FontWeight.w500, color: Colors.white)),
                const SizedBox(height: 14),
                Text('اختبار سرعة · تشخيص المشاكل · أمان الشبكة',
                    style: GoogleFonts.readexPro(fontSize: 22, color: Colors.white.withValues(alpha: 0.82))),
              ]),
            ),
            Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(48)),
              alignment: Alignment.center,
              child: const PulseRing(score: 96, level: Level.good, size: 220),
            ),
          ]),
        ));
      }),
      ThemeMode.light,
    ));
    await settle(t);
    await expectLater(find.byKey(const Key('fg')), matchesGoldenFile('out/feature_graphic.png'));
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    final m = mode == ThemeMode.light ? 'light' : 'dark';

    const tabs = {0: 'الرئيسية', 1: 'السرعة', 2: 'التشخيص', 3: 'السجل', 4: 'الإعدادات'};
    const names = {0: '1_home', 1: '2_speed', 2: '3_diagnostics', 3: '4_history', 4: '7_settings'};
    for (final e in tabs.entries) {
      testWidgets('${names[e.key]} $m', (t) async {
        t.view.physicalSize = const Size(1080, 2400);
        t.view.devicePixelRatio = 2.625;
        addTearDown(t.view.reset);
        AppState.I.themeMode = mode;
        await t.pumpWidget(wrap(const HomeShell(), mode));
        await settle(t);
        if (e.key != 0) {
          await t.tap(find.text(e.value).last);
          await settle(t);
        }
        await expectLater(find.byType(HomeShell), matchesGoldenFile('out/${names[e.key]}_$m.png'));
      });
    }

    testWidgets('5_security $m', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.625;
      addTearDown(t.view.reset);
      await t.pumpWidget(wrap(const SecurityScreen(), mode));
      await settle(t);
      await t.enterText(find.byType(TextField), 'Ahmed2024');
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t);
      await expectLater(find.byType(SecurityScreen), matchesGoldenFile('out/5_security_$m.png'));
    });

    testWidgets('6_nearby $m', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.625;
      addTearDown(t.view.reset);
      await t.pumpWidget(wrap(const NearbyScreen(), mode));
      await settle(t);
      await expectLater(find.byType(NearbyScreen), matchesGoldenFile('out/6_nearby_$m.png'));
    });
  }
}
