import 'package:flutter/material.dart';
import '../models/level.dart';
import '../services/diagnostics_service.dart';
import '../services/history_store.dart';
import '../services/monitor_service.dart';
import '../services/wifi_scan_service.dart';
import '../theme/np_colors.dart';
import '../theme/np_theme.dart';
import '../theme/tokens.dart';
import '../util/ar_format.dart';
import 'np_widgets.dart';

/// Diagnosis card: likely cause → evidence → one next step; technical details collapsed.
class InsightCard extends StatefulWidget {
  final Insight insight;
  final VoidCallback? onRetest;
  final bool busy;
  const InsightCard(this.insight, {super.key, this.onRetest, this.busy = false});
  @override
  State<InsightCard> createState() => _InsightCardState();
}

class _InsightCardState extends State<InsightCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final i = widget.insight;
    final (Color tint, Color surface, Color overline, String icon) = switch (i.severity) {
      Severity.critical => (c.poorText, c.poorSurface, c.poorText, 'alert'),
      Severity.warning => (c.fairText, c.fairSurface, c.fairText, 'alert'),
      Severity.info => (c.textAccent, c.accentSubtle, c.textAccent, 'info'),
      Severity.ok => (c.goodText, c.goodSurface, c.goodText, 'check'),
    };
    final retest = i.action == InsightAction.retest;
    final primary = i.severity == Severity.critical && retest;

    return NpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(icon, bg: surface, fg: tint, size: 40, iconSize: 20, radius: Rad.md),
          const SizedBox(width: Sp.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i.severity == Severity.ok ? 'النتيجة' : 'السبب المرجّح', style: T.overline(overline)),
              const SizedBox(height: 2),
              Text(i.title, style: T.titleS(c.textPrimary)),
            ]),
          ),
        ]),
        const SizedBox(height: Sp.lg),
        Text(i.body, style: T.bodyM(c.textSecondary)),
        const SizedBox(height: Sp.lg),
        EvidenceStrip(i.evidence),
        const SizedBox(height: Sp.lg),
        Row(children: [
          primary
              ? NpButton(i.actionLabel, icon: 'refresh', busy: widget.busy, onPressed: widget.onRetest)
              : NpButton.secondary(
                  i.actionLabel,
                  icon: retest ? 'refresh' : null,
                  busy: retest && widget.busy,
                  onPressed: retest ? widget.onRetest : () => showStepsSheet(context, i.title, i.steps),
                ),
          const Spacer(),
          CapabilityTag(inApp: i.capability == Capability.inApp),
        ]),
        const SizedBox(height: Sp.lg),
        Divider(height: 1, color: c.border),
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.only(top: Sp.md),
            child: Row(children: [
              Text('تفاصيل تقنية', style: T.labelS(c.textAccent)),
              const Spacer(),
              AnimatedRotation(
                turns: _open ? -0.25 : 0, // icon points left (RTL "forward"); down when open
                duration: const Duration(milliseconds: 180),
                child: NpIcon('chevron_forward', size: 16, color: c.textAccent),
              ),
            ]),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: Sp.md),
                  child: Column(children: [
                    for (final e in i.details.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(children: [
                            Text(e.key, style: T.monoCaption(c.textTertiary)),
                            const Spacer(),
                            Text(e.value, style: T.monoCaption(c.textPrimary)),
                          ]),
                        ),
                      ),
                  ]),
                ),
        ),
      ]),
    );
  }
}

/// 24 h stability strip: one bar per hour coloured by status, newest on the LEFT.
class StabilityTimeline extends StatelessWidget {
  final List<HourBucket> hours; // oldest first
  final double? stability;
  const StabilityTimeline({super.key, required this.hours, required this.stability});

  String _summary() {
    final measured = hours.where((h) => h.total > 0).toList();
    if (measured.isEmpty) return 'نراقب اتصالك كل دقيقة أثناء فتح التطبيق — ستظهر النتائج هنا.';
    final bad = measured.where((h) => h.level == Level.poor || h.level == Level.fair).toList();
    if (bad.isEmpty) return 'لا انقطاعات خلال الساعات التي راقبناها.';
    final last = bad.last.hour;
    final when = 'حوالي الساعة ${last.hour % 12 == 0 ? 12 : last.hour % 12} ${last.hour < 12 ? 'صباحاً' : 'مساءً'}';
    if (bad.length == 1) return 'انقطاع قصير $when';
    if (bad.length == 2) return 'انقطاعان قصيران، آخرهما $when';
    return '${bad.length} ساعات فيها انقطاعات، آخرها $when';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final pct = stability;
    final pctColor = pct == null
        ? c.textTertiary
        : pct >= 0.98
            ? c.goodText
            : pct >= 0.9
                ? c.fairText
                : c.poorText;
    return NpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('استقرار آخر 24 ساعة', style: T.labelM(c.textPrimary)),
          const Spacer(),
          Text(pct == null ? '—' : '${(pct * 100).toStringAsFixed(1)}%', style: T.metricS(pctColor)),
        ]),
        const SizedBox(height: Sp.md),
        Text(_summary(), style: T.bodyS(c.textSecondary)),
        const SizedBox(height: Sp.md),
        // RTL row: first child on the right = oldest hour; newest ends up on the left.
        SizedBox(
          height: 28,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < hours.length; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Container(
                  height: hours[i].total == 0 ? 10 : 28,
                  decoration: BoxDecoration(
                    color: switch (hours[i].level) {
                      Level.good => c.good.withValues(alpha: 0.85),
                      Level.fair => c.fair,
                      Level.poor => c.poor,
                      _ => c.track,
                    },
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ]),
        ),
        const SizedBox(height: Sp.md),
        Row(children: [
          Text(_axis(hours.first.hour), style: T.bodyS(c.textTertiary)),
          const Spacer(),
          Text(_axis(hours[12].hour), style: T.bodyS(c.textTertiary)),
          const Spacer(),
          Text('الآن', style: T.bodyS(c.textTertiary)),
        ]),
      ]),
    );
  }

  static String _axis(DateTime h) => '${h.hour % 12 == 0 ? 12 : h.hour % 12} ${h.hour < 12 ? 'ص' : 'م'}';
}

/// History list row: when + network, ↓/↑ values, verdict pill.
class ResultRow extends StatelessWidget {
  final TestRecord r;
  const ResultRow(this.r, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    Widget v(String arrow, Color col, double val) => Row(mainAxisSize: MainAxisSize.min, children: [
          Text(arrow, style: T.metricS(col)),
          const SizedBox(width: 3),
          Text(val >= 10 ? val.toStringAsFixed(0) : val.toStringAsFixed(1), style: T.metricS(c.textPrimary)),
        ]);
    return NpCard(
      elevated: false,
      padding: const EdgeInsets.symmetric(horizontal: Sp.lg, vertical: 12),
      child: Row(children: [
        IconBadge('wifi', bg: c.bgSubtle, fg: c.textSecondary),
        const SizedBox(width: Sp.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ArFormat.relativeDayTime(r.at), style: T.labelM(c.textPrimary), overflow: TextOverflow.ellipsis),
            if (r.ssid.isNotEmpty) Text(r.ssid, style: T.bodyS(c.textTertiary), overflow: TextOverflow.ellipsis),
          ]),
        ),
        const SizedBox(width: Sp.sm),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            v('↑', c.dataUpload, r.uploadMbps),
            const SizedBox(width: 10),
            v('↓', c.dataDownload, r.downloadMbps),
          ]),
        ),
        const SizedBox(width: Sp.md),
        StatusPill(r.level),
      ]),
    );
  }
}

/// Nearby network: horizontal signal meter coloured by quality, verdict word,
/// dBm secondary, optional channel-congestion tag.
class NearbyNetworkRow extends StatelessWidget {
  final NearbyNetwork n;
  final int crowd;
  const NearbyNetworkRow(this.n, {super.key, this.crowd = 0});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final p = n.level.palette(context);
    final congested = crowd >= 3;
    return NpCard(
      elevated: false,
      padding: const EdgeInsets.symmetric(horizontal: Sp.lg, vertical: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconBadge('wifi', bg: n.level == Level.poor ? c.bgSubtle : p.surface, fg: p.text),
        const SizedBox(width: Sp.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(n.ssid, style: T.labelM(c.textPrimary), overflow: TextOverflow.ellipsis),
              ),
              if (n.secured) ...[const SizedBox(width: 6), NpIcon('lock', size: 14, color: c.textTertiary)],
              const Spacer(),
              Text(n.quality, style: T.labelS(p.text)),
              const SizedBox(width: 6),
              Text('${n.rssi} dBm', textDirection: TextDirection.ltr, style: T.monoCaption(c.textTertiary)),
            ]),
            const SizedBox(height: 6),
            Meter(value: Scoring.signalFraction(n.rssi), color: p.solid),
            const SizedBox(height: 6),
            Row(children: [
              Text(
                '${n.band} · ${n.secured ? 'CH ${n.channel}' : 'OPEN'}',
                textDirection: TextDirection.ltr,
                style: T.monoCaption(c.textTertiary),
              ),
              const Spacer(),
              if (congested)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: c.fairSurface, borderRadius: BorderRadius.circular(Rad.full)),
                  child: Text('قناة مزدحمة · ${ArFormat.networks(crowd)}', style: T.labelS(c.fairText)),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// The connected network (accent/subtle row): bars + word, details secondary.
class ConnectedNetworkRow extends StatelessWidget {
  final String ssid;
  final NearbyNetwork? info;
  final VoidCallback? onTap;
  const ConnectedNetworkRow({super.key, required this.ssid, this.info, this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final n = info;
    final p = (n?.level ?? Level.good).palette(context);
    final parts = <String>[
      'متصل',
      if (n != null) ArFormat.ltr(n.band),
      if (n != null) ArFormat.ltr(n.security),
      if (n != null) 'إشارة ${n.quality}',
    ];
    final br = BorderRadius.circular(Rad.md);
    return Material(
      color: c.accentSubtle,
      borderRadius: br,
      child: InkWell(
        borderRadius: br,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Sp.lg, vertical: 14),
          child: Row(children: [
            SignalBars(level: n?.bars ?? 4, color: p.solid),
            const SizedBox(width: Sp.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ssid, style: T.labelM(c.textPrimary), overflow: TextOverflow.ellipsis),
                Text(parts.join(' · '), style: T.bodyS(c.textAccent), overflow: TextOverflow.ellipsis),
              ]),
            ),
            if (n?.secured ?? false) ...[NpIcon('lock', size: 16, color: c.textSecondary), const SizedBox(width: Sp.md)],
            if (onTap != null) NpIcon('chevron_forward', size: 18, color: c.textSecondary),
          ]),
        ),
      ),
    );
  }
}
