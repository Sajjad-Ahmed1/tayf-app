import 'dart:math';
import 'package:flutter/material.dart';
import '../services/app_state.dart';
import '../services/history_store.dart';
import '../theme/np_colors.dart';
import '../theme/np_theme.dart';
import '../theme/tokens.dart';
import '../util/ar_format.dart';
import '../widgets/cards.dart';
import '../widgets/charts.dart';
import '../widgets/np_widgets.dart';
import '../widgets/tab_switcher.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  int _range = 1; // 0 = 24h, 1 = 7d, 2 = 30d
  static const _labels = ['24 ساعة', '7 أيام', '30 يوماً'];
  static const _avgLabels = ['متوسط 24 ساعة', 'متوسط 7 أيام', 'متوسط 30 يوماً'];
  static const _spans = [Duration(hours: 24), Duration(days: 7), Duration(days: 30)];

  /// Points newest-first: per test for 24 h, per-day averages otherwise.
  List<ChartPoint> _points(List<TestRecord> all) {
    final cutoff = DateTime.now().subtract(_spans[_range]);
    final inRange = all.where((r) => r.at.isAfter(cutoff)).toList();
    if (_range == 0) return [for (final r in inRange) ChartPoint(r.at, r.downloadMbps)];
    final byDay = <DateTime, List<double>>{};
    for (final r in inRange) {
      byDay.putIfAbsent(DateTime(r.at.year, r.at.month, r.at.day), () => []).add(r.downloadMbps);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final d in days) ChartPoint(d, byDay[d]!.reduce((a, b) => a + b) / byDay[d]!.length)];
  }

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final c = context.np;
        final all = s.history;
        final pts = _points(all);
        final now = DateTime.now();
        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Sp.xl, Sp.lg, Sp.xl, Sp.x2),
            children: [
              ScreenHeader('السجل', subtitle: ArFormat.range(now.subtract(_spans[_range]), now)),
              const SizedBox(height: Sp.lg),
              if (all.isEmpty)
                NoticeCard(
                  icon: 'history',
                  title: 'لا توجد اختبارات بعد',
                  body: 'كل اختبار سرعة تجريه يُحفظ هنا على جهازك فقط، لترى كيف يتغيّر اتصالك مع الوقت.',
                  actionLabel: 'اختبر السرعة',
                  onAction: () => TabSwitcher.of(context, Tabs.speed),
                )
              else ...[
                _chartCard(context, pts),
                const SizedBox(height: Sp.lg),
                const SectionTitle('آخر الاختبارات'),
                const SizedBox(height: Sp.lg),
                for (final r in all.take(30)) ...[
                  ResultRow(r),
                  const SizedBox(height: Sp.lg),
                ],
                if (all.length > 30)
                  Text('يُعرض آخر 30 اختباراً من ${all.length}.',
                      textAlign: TextAlign.center, style: T.bodyS(c.textTertiary)),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _chartCard(BuildContext context, List<ChartPoint> pts) {
    final c = context.np;
    final avg = pts.isEmpty ? null : pts.map((p) => p.value).reduce((a, b) => a + b) / pts.length;

    int? dip;
    if (pts.length >= 3 && avg != null) {
      var mi = 0;
      for (var i = 1; i < pts.length; i++) {
        if (pts[i].value < pts[mi].value) mi = i;
      }
      if (pts[mi].value < avg * 0.6) dip = mi;
    }

    String verdict;
    Color dot;
    if (pts.isEmpty) {
      verdict = 'لا توجد اختبارات في هذه الفترة.';
      dot = c.offline;
    } else if (pts.length < 3) {
      verdict = 'اختبارات قليلة حتى الآن — أجرِ المزيد لنحكم على ثبات اتصالك.';
      dot = c.offline;
    } else {
      final mean = avg!;
      final variance = pts.map((p) => (p.value - mean) * (p.value - mean)).reduce((a, b) => a + b) / pts.length;
      final cv = mean > 0 ? (variance == 0 ? 0 : sqrt(variance) / mean) : 0;
      final period = ['خلال اليوم', 'هذا الأسبوع', 'هذا الشهر'][_range];
      if (dip != null) {
        final d = pts[dip].at;
        final when = _range == 0 ? 'الساعة ${ArFormat.time(d)}' : 'يوم ${ArFormat.fullDay(d)}';
        verdict = 'أداء ${cv < 0.35 ? 'ثابت' : 'متذبذب'} $period، باستثناء هبوط حاد $when.';
        dot = c.poor;
      } else if (cv < 0.35) {
        verdict = 'أداء ثابت $period دون هبوط يُذكر.';
        dot = c.good;
      } else {
        verdict = 'أداء متذبذب $period — جرّب التشخيص لمعرفة السبب.';
        dot = c.fair;
      }
    }

    return NpCard(
      radius: Rad.xl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('التنزيل', style: T.labelM(c.textPrimary)),
          const Spacer(),
          SegmentedControl(labels: _labels, selected: _range, onChanged: (i) => setState(() => _range = i)),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(avg == null ? '—' : avg.round().toString(), style: T.metricL(c.textPrimary)),
          const SizedBox(width: Sp.sm),
          Text('Mbps', style: T.monoCaption(c.textTertiary)),
          const SizedBox(width: Sp.sm),
          Text(_avgLabels[_range], style: T.bodyS(c.textTertiary)),
        ]),
        const SizedBox(height: 14),
        if (pts.isNotEmpty)
          HistoryLineChart(
            points: pts,
            dipIndex: dip,
            axisLabel: (p) => _range == 0 ? '${p.at.hour}' : '${p.at.day}',
            tooltipTitle: (p) => '${p.value.round()} Mbps',
            tooltipSubtitle: (p) => _range == 0 ? ArFormat.relativeDayTime(p.at) : ArFormat.fullDay(p.at),
          ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: 10),
          decoration: BoxDecoration(color: c.bgSubtle, borderRadius: BorderRadius.circular(Rad.md)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(width: 8, height: 8, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
            ),
            const SizedBox(width: Sp.sm),
            Expanded(child: Text(verdict, style: T.bodyS(c.textPrimary))),
          ]),
        ),
      ]),
    );
  }

}
