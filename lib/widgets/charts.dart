import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/np_colors.dart';
import '../theme/np_theme.dart';

Path _smooth(List<Offset> pts) {
  final path = Path();
  if (pts.isEmpty) return path;
  path.moveTo(pts.first.dx, pts.first.dy);
  for (var i = 1; i < pts.length; i++) {
    final p0 = pts[i - 1], p1 = pts[i];
    final mx = (p0.dx + p1.dx) / 2;
    path.cubicTo(mx, p0.dy, mx, p1.dy, p1.dx, p1.dy);
  }
  return path;
}

void _dashedH(Canvas canvas, double y, double x0, double x1, Paint p, {double dash = 5, double gap = 4}) {
  var x = x0;
  while (x < x1) {
    canvas.drawLine(Offset(x, y), Offset(min(x + dash, x1), y), p);
    x += dash + gap;
  }
}

/// Live download waveform: accumulating trace + glowing head, dashed "your usual" baseline.
class LiveTrace extends StatelessWidget {
  final List<double> samples;
  final double? usual;
  final int expectedSamples; // samples the full download phase will produce
  const LiveTrace({super.key, required this.samples, this.usual, this.expectedSamples = 32});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    return SizedBox(
      height: 120,
      child: CustomPaint(
        size: Size.infinite,
        painter: _LiveTracePainter(samples, usual, expectedSamples, c.dataDownload, c.textTertiary,
            T.monoCaption(c.textTertiary)),
      ),
    );
  }
}

class _LiveTracePainter extends CustomPainter {
  final List<double> s;
  final double? usual;
  final int expected;
  final Color line, muted;
  final TextStyle labelStyle;
  _LiveTracePainter(this.s, this.usual, this.expected, this.line, this.muted, this.labelStyle);

  @override
  void paint(Canvas canvas, Size size) {
    final maxV = max(1.0, [...s, (usual ?? 0) * 1.15].fold<double>(0, max) * 1.1);
    double y(double v) => size.height - 4 - (v / maxV) * (size.height - 16);
    final usualY = usual == null ? null : y(usual!);

    if (usualY != null) {
      _dashedH(canvas, usualY, 0, size.width, Paint()
        ..color = muted.withValues(alpha: 0.7)
        ..strokeWidth = 1.25);
      final tp = TextPainter(
        text: TextSpan(text: 'معدلك ${usual!.round()}', style: labelStyle),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, Offset(4, usualY - tp.height - 2));
    }
    if (s.length < 2) return;
    final n = max(expected, s.length);
    final dx = size.width * 0.98 / (n - 1);
    final pts = [for (var i = 0; i < s.length; i++) Offset(i * dx, y(s[i]))];
    final path = _smooth(pts);
    final fill = Path.from(path)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, 0), Offset(0, size.height),
            [line.withValues(alpha: 0.35), line.withValues(alpha: 0.0)]),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(pts.last, 10, Paint()..color = line.withValues(alpha: 0.25));
    canvas.drawCircle(pts.last, 5, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_LiveTracePainter o) => true;
}

/// Small area sparkline (Health overview trend).
class Sparkline extends StatelessWidget {
  final List<double> values; // oldest first
  final Color color;
  final double width, height;
  const Sparkline({super.key, required this.values, required this.color, this.width = 120, this.height = 45});
  @override
  Widget build(BuildContext context) =>
      SizedBox(width: width, height: height, child: CustomPaint(painter: _SparkPainter(values, color)));
}

class _SparkPainter extends CustomPainter {
  final List<double> v;
  final Color color;
  _SparkPainter(this.v, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    if (v.length < 2) return;
    final lo = v.reduce(min), hi = v.reduce(max);
    final span = max(1e-6, hi - lo);
    final pts = [
      for (var i = 0; i < v.length; i++)
        Offset(i * size.width / (v.length - 1), size.height - 2 - (v[i] - lo) / span * (size.height - 6)),
    ];
    final path = _smooth(pts);
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: 0.18));
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.75);
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.v != v || o.color != color;
}

class ChartPoint {
  final DateTime at;
  final double value;
  const ChartPoint(this.at, this.value);
}

/// History line chart. RTL time axis: newest point on the LEFT. Auto dip marker,
/// touch scrubber + tooltip.
class HistoryLineChart extends StatefulWidget {
  final List<ChartPoint> points; // newest first
  final int? dipIndex;
  final String Function(ChartPoint) axisLabel;
  final String Function(ChartPoint) tooltipTitle;
  final String Function(ChartPoint) tooltipSubtitle;
  const HistoryLineChart({
    super.key,
    required this.points,
    required this.axisLabel,
    required this.tooltipTitle,
    required this.tooltipSubtitle,
    this.dipIndex,
  });
  @override
  State<HistoryLineChart> createState() => _HistoryLineChartState();
}

class _HistoryLineChartState extends State<HistoryLineChart> {
  int? _scrub;

  @override
  void didUpdateWidget(HistoryLineChart old) {
    super.didUpdateWidget(old);
    if (old.points.length != widget.points.length) _scrub = null;
  }

  int _indexAt(double x, double width) {
    final n = widget.points.length;
    if (n < 2) return 0;
    return (x / width * (n - 1)).round().clamp(0, n - 1);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    const chartH = 140.0;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final n = widget.points.length;
      final vals = widget.points.map((p) => p.value).toList();
      final maxV = max(1.0, vals.fold<double>(0, max) * 1.15);
      double xOf(int i) => n < 2 ? w / 2 : i * w / (n - 1);
      double yOf(double v) => chartH - 6 - v / maxV * (chartH - 20);

      // ~6 evenly spaced axis labels.
      final labelIdx = <int>{};
      if (n > 0) {
        final step = max(1, ((n - 1) / 6).ceil());
        for (var i = 0; i < n; i += step) {
          labelIdx.add(i);
        }
        labelIdx.add(n - 1);
      }

      final scrub = _scrub;
      return Directionality(
        textDirection: TextDirection.ltr,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => setState(() => _scrub = _indexAt(d.localPosition.dx, w)),
          onTapDown: (d) => setState(() => _scrub = _indexAt(d.localPosition.dx, w)),
          onHorizontalDragEnd: (_) {},
          child: SizedBox(
            height: chartH + 24,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                bottom: 24,
                child: CustomPaint(
                  painter: _HistoryPainter(
                    vals: vals,
                    maxV: maxV,
                    grid: c.border,
                    line: c.dataDownload,
                    dip: widget.dipIndex,
                    dipColor: c.poor,
                    surface: c.bgSurfaceRaised,
                    scrub: scrub,
                    scrubColor: c.textTertiary,
                  ),
                ),
              ),
              for (final i in labelIdx)
                Positioned(
                  left: (xOf(i) - 20).clamp(-8, w - 32),
                  width: 40,
                  top: chartH + 8,
                  child: Text(widget.axisLabel(widget.points[i]),
                      textAlign: TextAlign.center,
                      style: T.monoCaption(i == widget.dipIndex ? c.poorText : c.textTertiary)),
                ),
              if (scrub != null && scrub < n)
                Positioned(
                  top: 0,
                  left: xOf(scrub) > w * 0.55 ? null : xOf(scrub) + 8,
                  right: xOf(scrub) > w * 0.55 ? w - xOf(scrub) + 8 : null,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: c.bgInverse, borderRadius: BorderRadius.circular(10)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                      Text(widget.tooltipTitle(widget.points[scrub]), style: T.metricS(c.textInverse)),
                      Text(widget.tooltipSubtitle(widget.points[scrub]),
                          textDirection: TextDirection.rtl, style: T.bodyS(c.textInverse)),
                    ]),
                  ),
                ),
              if (scrub != null && scrub < n)
                Positioned(
                  left: xOf(scrub) - 5,
                  top: yOf(vals[scrub]) - 5,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                        color: c.dataDownload, shape: BoxShape.circle, border: Border.all(color: c.bgSurfaceRaised, width: 2)),
                  ),
                ),
            ]),
          ),
        ),
      );
    });
  }
}

class _HistoryPainter extends CustomPainter {
  final List<double> vals;
  final double maxV;
  final Color grid, line, dipColor, surface, scrubColor;
  final int? dip, scrub;
  _HistoryPainter({
    required this.vals,
    required this.maxV,
    required this.grid,
    required this.line,
    required this.dip,
    required this.dipColor,
    required this.surface,
    required this.scrub,
    required this.scrubColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in [0.25, 0.5, 0.75]) {
      canvas.drawLine(Offset(0, size.height * f), Offset(size.width, size.height * f), gp);
    }
    final n = vals.length;
    if (n == 0) return;
    double xOf(int i) => n < 2 ? size.width / 2 : i * size.width / (n - 1);
    double yOf(double v) => size.height - 6 - v / maxV * (size.height - 20);
    final pts = [for (var i = 0; i < n; i++) Offset(xOf(i), yOf(vals[i]))];
    if (n == 1) {
      canvas.drawCircle(pts.first, 4, Paint()..color = line);
    } else {
      final path = _smooth(pts);
      final fill = Path.from(path)
        ..lineTo(pts.last.dx, size.height)
        ..lineTo(pts.first.dx, size.height)
        ..close();
      canvas.drawPath(
          fill,
          Paint()
            ..shader = ui.Gradient.linear(
                Offset.zero, Offset(0, size.height), [line.withValues(alpha: 0.18), line.withValues(alpha: 0.02)]));
      canvas.drawPath(
          path,
          Paint()
            ..color = line
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round);
    }
    if (scrub != null && scrub! < n) {
      final x = xOf(scrub!);
      final sp = Paint()
        ..color = scrubColor
        ..strokeWidth = 1;
      var y = 0.0;
      while (y < size.height) {
        canvas.drawLine(Offset(x, y), Offset(x, min(y + 3, size.height)), sp);
        y += 6;
      }
    }
    if (dip != null && dip! < n) {
      canvas.drawCircle(pts[dip!], 6, Paint()..color = surface);
      canvas.drawCircle(pts[dip!], 4, Paint()..color = dipColor);
    }
  }

  @override
  bool shouldRepaint(_HistoryPainter o) => true;
}

/// One evidence track: a thin line over time, coloured per-sample; failed
/// samples dip to the bottom. Shares its x-axis with the other tracks.
class EvidenceTrack extends StatelessWidget {
  final List<double?> values; // oldest first; null = failure
  final Color color, failColor;
  final bool higherIsWorse;
  const EvidenceTrack({super.key, required this.values, required this.color, required this.failColor, this.higherIsWorse = true});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 32,
        child: CustomPaint(size: Size.infinite, painter: _TrackPainter(values, color, failColor, higherIsWorse)),
      );
}

class _TrackPainter extends CustomPainter {
  final List<double?> v;
  final Color color, fail;
  final bool higherIsWorse;
  _TrackPainter(this.v, this.color, this.fail, this.higherIsWorse);
  @override
  void paint(Canvas canvas, Size size) {
    if (v.length < 2) return;
    final ok = v.whereType<double>().toList();
    final hi = ok.isEmpty ? 1.0 : max(1.0, ok.reduce(max));
    double y(double? x) {
      if (x == null) return size.height - 2;
      final t = (x / hi).clamp(0.0, 1.0);
      // "Worse" goes down so every track reads the same way.
      return higherIsWorse ? 4 + t * (size.height - 8) : size.height - 4 - t * (size.height - 8);
    }

    final dx = size.width / (v.length - 1);
    for (var i = 1; i < v.length; i++) {
      final bad = v[i] == null || v[i - 1] == null;
      canvas.drawLine(
        Offset((i - 1) * dx, y(v[i - 1])),
        Offset(i * dx, y(v[i])),
        Paint()
          ..color = bad ? fail : color
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_TrackPainter o) => true;
}
