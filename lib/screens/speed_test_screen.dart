import 'dart:math';
import 'package:flutter/material.dart';
import '../models/level.dart';
import '../services/app_state.dart';
import '../services/history_store.dart';
import '../services/speed_test_service.dart';
import '../theme/np_colors.dart';
import '../theme/np_theme.dart';
import '../theme/tokens.dart';
import '../util/ar_format.dart';
import '../widgets/charts.dart';
import '../widgets/np_widgets.dart';
import '../widgets/tab_switcher.dart';

class SpeedTestScreen extends StatefulWidget {
  const SpeedTestScreen({super.key});
  @override
  State<SpeedTestScreen> createState() => _SpeedTestScreenState();
}

class _SpeedTestScreenState extends State<SpeedTestScreen> {
  final _svc = SpeedTestService();
  SpeedProgress? _p;
  SpeedResult? _result;
  bool _running = false;
  String? _error;
  String? _city;

  @override
  void initState() {
    super.initState();
    _svc.serverCity().then((v) {
      if (mounted && v != null) setState(() => _city = v);
    });
  }

  @override
  void dispose() {
    _svc.cancel();
    super.dispose();
  }

  String get _server => _city == null ? 'خادم Cloudflare' : 'خادم $_city';

  Future<void> _run() async {
    setState(() {
      _running = true;
      _result = null;
      _error = null;
      _p = null;
    });
    try {
      final r = await _svc.run(onProgress: (p) {
        if (mounted) setState(() => _p = p);
      });
      if (r.downloadMbps <= 0 && r.uploadMbps <= 0) {
        throw Exception('no data');
      }
      final ssid = AppState.I.network?.ssid ?? '';
      await AppState.I.addRecord(TestRecord(DateTime.now(), r.downloadMbps, r.uploadMbps, r.latencyMs, ssid));
      if (mounted) setState(() => _result = r);
    } on SpeedTestCancelled {
      if (mounted) setState(() => _p = null);
    } catch (_) {
      if (mounted) {
        setState(() {
          _p = null;
          _error = 'تعذّر إكمال الاختبار. تأكد من اتصالك بالإنترنت ثم أعد المحاولة.';
        });
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  void _stop() => _svc.cancel();

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final ssid = s.network?.ssid;
        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Sp.xl, Sp.lg, Sp.xl, Sp.x2),
            children: [
              ScreenHeader('اختبار السرعة', subtitle: [if (ssid != null) ssid, _server].join(' · ')),
              const SizedBox(height: Sp.lg),
              _liveCard(context, s),
              if (s.lastTest != null) ...[
                const SizedBox(height: Sp.lg),
                _HealthOverview(state: s),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _liveCard(BuildContext context, AppState s) {
    final c = context.np;
    final p = _p;
    final phase = p?.phase ?? (_result != null ? SpeedPhase.done : SpeedPhase.idle);
    final usual = s.history.length > 1 ? s.usualDownload() : null;

    // Number + label shown in the hero.
    String label;
    double? value;
    switch (phase) {
      case SpeedPhase.idle:
        label = s.lastTest != null ? 'آخر قياس للتنزيل' : 'جاهز للبدء';
        value = s.lastTest?.downloadMbps;
      case SpeedPhase.latency:
        label = 'نقيس زمن الاستجابة…';
        value = null;
      case SpeedPhase.download:
        label = 'التنزيل الآن';
        value = p!.liveMbps;
      case SpeedPhase.upload:
        label = 'الرفع الآن';
        value = p!.liveMbps;
      case SpeedPhase.done:
        label = 'التنزيل';
        value = _result?.downloadMbps ?? p?.downloadMbps;
    }

    // Live verdict under the number.
    String? verdict;
    Color verdictColor = c.textSecondary;
    final shownDown = phase == SpeedPhase.download ? value : (phase == SpeedPhase.done || phase == SpeedPhase.idle ? value : null);
    if (shownDown != null && shownDown > 0 && phase != SpeedPhase.upload) {
      final meaning = Scoring.downloadMeaning(shownDown);
      if (usual != null && usual > 0) {
        final above = shownDown >= usual * 0.95;
        verdict = '${above ? 'أعلى من معدلك المعتاد' : 'أقل من معدلك المعتاد'} — $meaning';
        verdictColor = above ? c.goodText : c.fairText;
      } else {
        verdict = meaning;
        verdictColor = Scoring.downloadLevel(shownDown).palette(context).text;
      }
    } else if (phase == SpeedPhase.upload) {
      verdict = Scoring.uploadMeaning(value ?? 0);
    }

    final latency = p?.latencyMs ?? _result?.latencyMs ?? -1;
    final trace = p?.trace ?? const <double>[];

    String footer;
    if (_running && p != null) {
      footer = 'متبقٍ ${p.secondsLeft.ceil()} ثوانٍ · $_server';
    } else if (_error != null) {
      footer = _error!;
    } else if (phase == SpeedPhase.done) {
      footer = 'اكتمل الاختبار · $_server';
    } else {
      footer = 'يستغرق نحو 15 ثانية ويستهلك قرابة ${_dataEstimate(s)} من البيانات';
    }

    return NpCard(
      radius: Rad.xl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: _PhasePill('الاستجابة', _state(phase, SpeedPhase.latency), detail: latency > 0 ? '$latency ms' : null)),
          const SizedBox(width: 6),
          Expanded(child: _PhasePill('التنزيل', _state(phase, SpeedPhase.download))),
          const SizedBox(width: 6),
          Expanded(child: _PhasePill('الرفع', _state(phase, SpeedPhase.upload))),
        ]),
        const SizedBox(height: Sp.lg),
        Text(label, style: T.labelS(c.textTertiary)),
        const SizedBox(height: 2),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value == null ? '—' : value.toStringAsFixed(1), style: T.metricXL(c.textPrimary)),
                ),
              ),
              const SizedBox(width: Sp.sm),
              Text('Mbps', style: T.monoCaption(c.textTertiary)),
            ],
          ),
        ),
        if (verdict != null) Text(verdict, style: T.bodyS(verdictColor)),
        if (phase == SpeedPhase.done && _result != null) ...[
          const SizedBox(height: Sp.sm),
          Text(
            'الرفع ${_result!.uploadMbps.toStringAsFixed(1)} Mbps · الاستجابة ${_result!.latencyMs < 0 ? '—' : '${_result!.latencyMs} ms'}',
            style: T.bodyS(c.textSecondary),
          ),
        ],
        const SizedBox(height: Sp.lg),
        if (trace.length >= 2 || usual != null) ...[
          LiveTrace(samples: trace, usual: usual),
          const SizedBox(height: Sp.lg),
        ],
        Row(children: [
          Expanded(child: Text(footer, style: T.bodyS(_error != null ? c.poorText : c.textTertiary))),
          const SizedBox(width: Sp.md),
          _running
              ? NpButton.secondary('إيقاف', onPressed: _stop)
              : NpButton(phase == SpeedPhase.done || _error != null ? 'أعد الاختبار' : 'ابدأ الاختبار',
                  icon: 'speed', onPressed: _run),
        ]),
      ]),
    );
  }

  String _dataEstimate(AppState s) {
    final d = s.lastTest?.downloadMbps;
    if (d == null) return '50–300 MB';
    final mb = (d * 8 + (s.lastTest!.uploadMbps * 6)) / 8;
    return mb < 1000 ? '${max(5, mb.round())} MB' : '${(mb / 1000).toStringAsFixed(1)} GB';
  }

  _PS _state(SpeedPhase cur, SpeedPhase of) {
    if (cur == SpeedPhase.done) return _PS.done;
    if (cur == SpeedPhase.idle) return _PS.pending;
    if (cur == of) return _PS.active;
    return cur.index > of.index ? _PS.done : _PS.pending;
  }
}

enum _PS { pending, active, done }

class _PhasePill extends StatelessWidget {
  final String label;
  final _PS state;
  final String? detail;
  const _PhasePill(this.label, this.state, {this.detail});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final (Color bg, Color fg) = switch (state) {
      _PS.done => (c.goodSurface, c.goodText),
      _PS.active => (c.accentSubtle, c.textAccent),
      _PS.pending => (c.bgSubtle, c.textTertiary),
    };
    return Semantics(
      label: '$label ${state == _PS.done ? 'اكتمل' : state == _PS.active ? 'جارٍ' : 'لم يبدأ'}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (state == _PS.done)
            NpIcon('check', size: 14, color: fg)
          else
            Container(width: 7, height: 7, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Flexible(child: Text(label, style: T.labelS(fg), overflow: TextOverflow.ellipsis)),
        ]),
      ),
    );
  }
}

/// Compact overview: score + trend + comparison to the user's usual + three felt sub-metrics.
class _HealthOverview extends StatelessWidget {
  final AppState state;
  const _HealthOverview({required this.state});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final last = state.lastTest!;
    final p = last.level.palette(context);
    final trend = state.history.take(12).toList().reversed.map((r) => r.score.toDouble()).toList();
    final prev = state.history.skip(1).take(20).toList();
    String comparison;
    if (prev.isEmpty) {
      comparison = Scoring.meaning(last.level);
    } else {
      final avg = prev.map((r) => r.score).reduce((a, b) => a + b) / prev.length;
      final d = (last.score - avg).round();
      comparison = d == 0
          ? 'مطابق لمعدلك المعتاد'
          : d > 0
              ? 'أعلى من معدلك بـ $d ${d == 1 ? 'نقطة' : 'نقاط'}'
              : 'أقل من معدلك بـ ${-d} ${-d == 1 ? 'نقطة' : 'نقاط'}';
    }
    final stability = state.monitor.stability();

    Widget sub(String value, String label, double fill, Color color) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, textDirection: TextDirection.ltr, style: T.metricS(c.textPrimary)),
            const SizedBox(height: 4),
            Text(label, style: T.bodyS(c.textTertiary)),
            const SizedBox(height: 4),
            Meter(value: fill, color: color, height: 4),
          ]),
        );

    return NpCard(
      radius: Rad.xl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('صحة الاتصال', style: T.labelM(c.textPrimary)),
              Text(ArFormat.fullDay(last.at), style: T.bodyS(c.textTertiary)),
            ]),
          ),
          Tooltip(
            message: 'السجل',
            child: Material(
              color: c.bgSubtle,
              borderRadius: BorderRadius.circular(Rad.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(Rad.md),
                onTap: () => TabSwitcher.of(context, Tabs.history),
                child: SizedBox(width: 36, height: 36, child: Center(child: NpIcon('calendar', size: 18, color: c.textSecondary))),
              ),
            ),
          ),
        ]),
        const SizedBox(height: Sp.lg),
        Container(
          padding: const EdgeInsets.all(Sp.lg),
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(Rad.lg)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${last.score}', style: T.metricXL(c.textPrimary)),
                Text(comparison, style: T.bodyS(p.text)),
              ]),
            ),
            if (trend.length >= 2) ...[
              const SizedBox(width: Sp.lg),
              Sparkline(values: trend, color: p.solid),
            ],
          ]),
        ),
        const SizedBox(height: Sp.lg),
        Row(children: [
          sub(stability == null ? '—' : '${(stability * 100).toStringAsFixed(1)}%', 'الثبات', stability ?? 0, c.good),
          const SizedBox(width: 14),
          sub('${last.downloadMbps.round()} Mbps', 'السرعة',
              (log(last.downloadMbps + 1) / log(301)).clamp(0.0, 1.0), c.dataDownload),
          const SizedBox(width: 14),
          sub(last.latencyMs < 0 ? '—' : '${last.latencyMs} ms', 'الاستجابة',
              last.latencyMs < 0 ? 0 : (1 - (last.latencyMs - 10) / 190).clamp(0.0, 1.0), c.dataLatency),
        ]),
      ]),
    );
  }
}
