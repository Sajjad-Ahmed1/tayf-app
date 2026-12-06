import 'dart:io';
import 'package:flutter/material.dart';
import '../models/level.dart';
import '../services/app_state.dart';
import '../services/diagnostics_service.dart';
import '../theme/np_colors.dart';
import '../theme/np_theme.dart';
import '../theme/tokens.dart';
import '../util/ar_format.dart';
import '../widgets/cards.dart';
import '../widgets/np_widgets.dart';
import '../widgets/tab_switcher.dart';
import 'nearby_screen.dart';
import 'security_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final c = context.np;
        final net = s.network;
        final last = s.lastTest;
        final mobile = Platform.isAndroid || Platform.isIOS;

        String subtitle;
        if (net == null) {
          subtitle = 'جارٍ التحقق من الاتصال…';
        } else if (!net.online) {
          subtitle = 'غير متصل بأي شبكة';
        } else if (!net.onWifi) {
          subtitle = 'متصل ببيانات الهاتف';
        } else {
          subtitle = net.ssid ?? 'متصل بشبكة Wi‑Fi';
        }

        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () async {
              await s.refreshNetwork();
              await s.scanNearby();
              await s.runDiagnostics();
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Sp.xl, Sp.lg, Sp.xl, Sp.x2),
              children: [
                ScreenHeader(ArFormat.greeting(), subtitle: subtitle),
                const SizedBox(height: Sp.lg),
                _ConnectionSummary(state: s),
                if (last != null) ...[
                  const SizedBox(height: Sp.lg),
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                        child: MetricTile(
                          label: 'التنزيل',
                          value: _fmt(last.downloadMbps),
                          unit: 'Mbps',
                          verdict: Scoring.downloadMeaning(last.downloadMbps),
                          keyColor: c.dataDownload,
                          icon: 'arrow_down',
                        ),
                      ),
                      const SizedBox(width: Sp.md),
                      Expanded(
                        child: MetricTile(
                          label: 'الرفع',
                          value: _fmt(last.uploadMbps),
                          unit: 'Mbps',
                          verdict: Scoring.uploadMeaning(last.uploadMbps),
                          keyColor: c.dataUpload,
                          icon: 'arrow_up',
                        ),
                      ),
                    ]),
                  ),
                ],
                if (mobile && !s.locationGranted) ...[
                  const SizedBox(height: Sp.lg),
                  NoticeCard(
                    icon: 'wifi',
                    title: 'اسمح بقراءة معلومات الشبكة',
                    body: 'نحتاج إذن الموقع لقراءة اسم شبكتك وقوة إشارتها والشبكات القريبة. '
                        'لا نتتبّع موقعك ولا نرسل أي بيانات.',
                    actionLabel: 'منح الإذن',
                    onAction: () => s.requestLocation(),
                  ),
                ],
                if (s.diag != null) ...[
                  const SizedBox(height: Sp.lg),
                  SectionTitle(s.diag!.hasProblems ? 'يستحق انتباهك' : 'حالة الشبكة'),
                  const SizedBox(height: Sp.lg),
                  InsightCard(
                    s.diag!.insights.first,
                    busy: s.diagRunning,
                    onRetest: () => s.runDiagnostics(),
                  ),
                ],
                const SizedBox(height: Sp.lg),
                StabilityTimeline(hours: s.monitor.hours(), stability: s.monitor.stability()),
                const SizedBox(height: Sp.lg),
                const SectionTitle('أدوات'),
                const SizedBox(height: Sp.lg),
                Row(children: [
                  Expanded(child: _ToolCard(icon: 'shield', label: 'أمان الشبكة', page: () => const SecurityScreen())),
                  const SizedBox(width: Sp.md),
                  Expanded(child: _ToolCard(icon: 'wifi', label: 'الشبكات القريبة', page: () => const NearbyScreen())),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _fmt(double v) => v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}

/// Home hero: verdict headline + practical meaning + two next actions.
class _ConnectionSummary extends StatelessWidget {
  final AppState state;
  const _ConnectionSummary({required this.state});

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final last = state.lastTest;
    final diag = state.diag;
    final offline = (state.network != null && !state.network!.online) || (diag != null && !diag.internetOk);

    final Level level;
    final int? score;
    if (offline) {
      level = Level.offline;
      score = null;
    } else if (last != null) {
      score = last.score;
      level = last.level;
    } else {
      level = Level.unknown;
      score = null;
    }

    final caption = <String>[
      if (state.network?.ssid != null) ArFormat.ltr(state.network!.ssid!),
      if (state.connected != null) ArFormat.ltr(state.connected!.band),
      if (last != null) 'آخر فحص ${ArFormat.ago(last.at)}',
    ].join(' · ');

    return NpCard(
      radius: Rad.xl,
      padding: const EdgeInsets.all(Sp.x2),
      child: Column(children: [
        PulseRing(score: score, level: level),
        const SizedBox(height: Sp.lg),
        StatusPill(level),
        const SizedBox(height: Sp.lg),
        Text(Scoring.headline(level), textAlign: TextAlign.center, style: T.titleL(c.textPrimary)),
        const SizedBox(height: Sp.lg),
        Text(Scoring.meaning(level), textAlign: TextAlign.center, style: T.bodyM(c.textSecondary)),
        if (caption.isNotEmpty) ...[
          const SizedBox(height: Sp.lg),
          Text(caption, textAlign: TextAlign.center, style: T.monoCaption(c.textTertiary)),
        ],
        const SizedBox(height: Sp.lg),
        Row(children: [
          Expanded(
            child: NpButton('اختبر السرعة', icon: 'speed', onPressed: () => TabSwitcher.of(context, Tabs.speed)),
          ),
          const SizedBox(width: Sp.md),
          Expanded(
            child: NpButton.secondary('شخّص المشكلة', icon: 'pulse', onPressed: () {
              TabSwitcher.of(context, Tabs.diagnostics);
              if (diag == null || diag.insights.first.severity != Severity.ok) state.runDiagnostics();
            }),
          ),
        ]),
      ]),
    );
  }
}

class _ToolCard extends StatelessWidget {
  final String icon, label;
  final Widget Function() page;
  const _ToolCard({required this.icon, required this.label, required this.page});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    return NpCard(
      padding: const EdgeInsets.all(Sp.lg),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page())),
      child: Row(children: [
        IconBadge(icon, bg: c.accentSubtle, fg: c.textAccent),
        const SizedBox(width: Sp.md),
        Expanded(child: Text(label, style: T.labelM(c.textPrimary))),
      ]),
    );
  }
}
