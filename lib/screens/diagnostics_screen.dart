import 'package:flutter/material.dart';
import '../services/app_state.dart';
import '../services/monitor_service.dart';
import '../theme/np_colors.dart';
import '../theme/np_theme.dart';
import '../theme/tokens.dart';
import '../util/ar_format.dart';
import '../widgets/cards.dart';
import '../widgets/charts.dart';
import '../widgets/np_widgets.dart';
import 'nearby_screen.dart';
import 'security_screen.dart';

class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final c = context.np;
        final d = s.diag;
        String subtitle;
        if (d == null) {
          subtitle = 'نفحص الراوتر وخدمة DNS والإنترنت…';
        } else if (!d.hasProblems) {
          subtitle = 'كل شيء يبدو سليماً · ${ArFormat.ago(d.at)}';
        } else {
          final n = d.problemCount;
          subtitle = n == 1 ? 'أمر واحد يستحق المتابعة الآن' : (n == 2 ? 'أمران يستحقان المتابعة الآن' : '$n أمور تستحق المتابعة الآن');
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
                ScreenHeader('التشخيص', subtitle: subtitle),
                const SizedBox(height: Sp.lg),
                if (d == null)
                  NpCard(
                    child: Row(children: [
                      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: Sp.md),
                      Expanded(child: Text('جارٍ الفحص… يستغرق بضع ثوانٍ', style: T.bodyM(c.textSecondary))),
                    ]),
                  )
                else
                  for (final i in d.insights) ...[
                    InsightCard(i, busy: s.diagRunning, onRetest: () => s.runDiagnostics()),
                    const SizedBox(height: Sp.lg),
                  ],
                _EvidenceTimeline(samples: s.monitor.recent(60)),
                const SizedBox(height: Sp.lg),
                const SectionTitle('أدوات أخرى'),
                const SizedBox(height: Sp.lg),
                _LinkRow(icon: 'shield', label: 'أمان الشبكة', hint: 'افحص قوة رمز شبكتك', page: () => const SecurityScreen()),
                const SizedBox(height: Sp.md),
                _LinkRow(icon: 'wifi', label: 'الشبكات القريبة', hint: 'قوة الإشارة وازدحام القنوات', page: () => const NearbyScreen()),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LinkRow extends StatelessWidget {
  final String icon, label, hint;
  final Widget Function() page;
  const _LinkRow({required this.icon, required this.label, required this.hint, required this.page});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    return NpCard(
      elevated: false,
      padding: const EdgeInsets.symmetric(horizontal: Sp.lg, vertical: 12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page())),
      child: Row(children: [
        IconBadge(icon, bg: c.accentSubtle, fg: c.textAccent),
        const SizedBox(width: Sp.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: T.labelM(c.textPrimary)),
            Text(hint, style: T.bodyS(c.textTertiary)),
          ]),
        ),
        NpIcon('chevron_forward', size: 18, color: c.textTertiary),
      ]),
    );
  }
}

/// Correlated evidence: tracks sharing a highlighted problem window,
/// before → during chips, and a one-sentence conclusion.
class _EvidenceTimeline extends StatelessWidget {
  final List<ProbeSample> samples; // oldest first
  const _EvidenceTimeline({required this.samples});

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    if (samples.length < 5) {
      return NpCard(
        radius: Rad.xl,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('سجل الأدلة', style: T.titleS(c.textPrimary)),
          const SizedBox(height: Sp.sm),
          Text('نراقب الاستجابة كل دقيقة أثناء فتح التطبيق. بعد بضع دقائق سنعرض هنا ما يحدث لاتصالك عبر الوقت.',
              style: T.bodyS(c.textSecondary)),
        ]),
      );
    }

    // Newest on the LEFT (RTL time axis) → draw newest-first left-to-right.
    final v = samples.reversed.toList();
    final ok = v.where((s) => s.ok).map((s) => s.latencyMs).toList()..sort();
    final median = ok.isEmpty ? 0 : ok[ok.length ~/ 2];
    bool bad(ProbeSample s) => !s.ok || (median > 0 && s.latencyMs > median * 3 && s.latencyMs > 80);

    // Longest contiguous problem run.
    int? ws, we;
    int? cs;
    for (var i = 0; i <= v.length; i++) {
      final isBad = i < v.length && bad(v[i]);
      if (isBad) {
        cs ??= i;
      } else if (cs != null) {
        if (ws == null || (i - cs) > (we! - ws + 1)) {
          ws = cs;
          we = i - 1;
        }
        cs = null;
      }
    }

    final hasWindow = ws != null;
    String title;
    List<String> chips = [];
    String conclusion;
    if (hasWindow) {
      // In newest-first order, `we` is the older edge.
      final from = v[we!].at, to = v[ws].at;
      title = 'ماذا حدث بين ${ArFormat.time(from)} و ${ArFormat.time(to)}؟';
      final during = v.sublist(ws, we + 1);
      final outside = [...v.sublist(0, ws), ...v.sublist(we + 1)];
      double lossOf(List<ProbeSample> l) => l.isEmpty ? 0 : l.where((s) => !s.ok).length / l.length * 100;
      int latOf(List<ProbeSample> l) {
        final o = l.where((s) => s.ok).map((s) => s.latencyMs).toList()..sort();
        return o.isEmpty ? -1 : o[o.length ~/ 2];
      }

      final lb = lossOf(outside), ld = lossOf(during);
      final tb = latOf(outside), td = latOf(during);
      chips = [
        'loss ${lb.toStringAsFixed(0)} → ${ld.toStringAsFixed(0)}%',
        if (tb >= 0) 'latency $tb → ${td < 0 ? '∞' : td} ms',
      ];
      conclusion = ld >= 99
          ? 'انقطع الاتصال بالكامل خلال هذه الفترة ثم عاد. إن تكرّر ذلك فالراوتر أو المزوّد هما السبب المرجّح.'
          : 'ارتفعت الاستجابة وفُقدت بعض الحزم في نفس اللحظة ثم عادت معاً — غالباً بسبب ضغط مؤقت على الشبكة أو ضعف الإشارة.';
    } else {
      title = 'آخر ${samples.length} دقيقة من المراقبة';
      conclusion = 'الاستجابة ثابتة ولم يُفقد أي اتصال خلال هذه الفترة.';
    }

    final latencies = [for (final s in v) s.ok ? s.latencyMs.toDouble() : null];
    final loss = [for (final s in v) s.ok ? 0.0 : 1.0];

    Widget track(String label, Widget t) => SizedBox(
          height: 46,
          child: Row(children: [
            SizedBox(width: 74, child: Text(label, style: T.bodyS(c.textSecondary))),
            Expanded(child: t),
          ]),
        );

    return NpCard(
      radius: Rad.xl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: T.titleS(c.textPrimary)),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, box) {
          final trackW = box.maxWidth - 74;
          final n = v.length;
          double xOf(int i) => n < 2 ? 0 : i * trackW / (n - 1);
          return Stack(children: [
            if (hasWindow)
              Positioned(
                // Track area is on the LEFT (label column is on the right in RTL).
                left: (xOf(ws!) - 6).clamp(0, trackW),
                width: (xOf(we!) - xOf(ws) + 12).clamp(12, trackW),
                top: 18,
                bottom: 0,
                child: Container(decoration: BoxDecoration(color: c.poorSurface, borderRadius: BorderRadius.circular(8))),
              ),
            Column(children: [
              SizedBox(
                height: 18,
                child: hasWindow
                    ? Align(
                        alignment: Alignment(
                            ((xOf(ws!) + xOf(we!)) / 2 / box.maxWidth) * 2 - 1, 0),
                        child: Text('نافذة المشكلة', style: T.labelS(c.poorText)),
                      )
                    : null,
              ),
              track('الاستجابة', EvidenceTrack(values: latencies, color: c.dataLatency, failColor: c.poor)),
              Divider(height: 1, color: c.border),
              track('فقد الحزم', EvidenceTrack(values: loss, color: c.good, failColor: c.poor)),
            ]),
          ]);
        }),
        const SizedBox(height: 6),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(children: [
            Text('الآن', style: T.labelS(c.textTertiary)),
            const Spacer(),
            Text(ArFormat.time(v.last.at), style: T.labelS(c.textTertiary)),
            const SizedBox(width: 74),
          ]),
        ),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final ch in chips) MonoChip(ch)]),
        ],
        const SizedBox(height: 14),
        Text(conclusion, style: T.bodyS(c.textSecondary)),
      ]),
    );
  }
}
