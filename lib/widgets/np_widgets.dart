import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/level.dart';
import '../theme/np_colors.dart';
import '../theme/np_theme.dart';
import '../theme/tokens.dart';

// NOTE ON LAYOUT: the app runs in RTL. In a Row the FIRST child sits on the
// RIGHT, and CrossAxisAlignment.start means "right". Figma frames are authored
// left-to-right, so Figma row children appear here in reverse order.

/// Tayf line icon exported from Figma (assets/icons/*.svg), tinted per context.
class NpIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  const NpIcon(this.name, {super.key, this.size = 20, this.color});
  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        'assets/icons/$name.svg',
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color ?? context.np.textPrimary, BlendMode.srcIn),
      );
}

/// Rounded raised surface (radius lg = 16, or xl = 24 for hero cards).
class NpCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;
  final bool elevated;
  final bool bordered;
  final VoidCallback? onTap;
  const NpCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Sp.xl),
    this.color,
    this.radius = Rad.lg,
    this.elevated = true,
    this.bordered = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final br = BorderRadius.circular(radius);
    final content = Padding(padding: padding, child: child);
    return Container(
      decoration: BoxDecoration(
        color: color ?? c.bgSurfaceRaised,
        borderRadius: br,
        border: bordered ? Border.all(color: c.border) : null,
        boxShadow: elevated ? Elev.e1 : null,
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(borderRadius: br, onTap: onTap, child: content),
            ),
    );
  }
}

/// Screen title block: Title/L + Body/S subtitle, with an optional back chevron.
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool back;
  final Widget? trailing; // shown on the far (left) side
  const ScreenHeader(this.title, {super.key, this.subtitle, this.back = false, this.trailing});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Sp.xs),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: T.titleL(c.textPrimary)),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: T.bodyS(c.textTertiary)),
            ],
          ]),
        ),
        if (trailing != null) trailing!,
        if (back)
          IconButton(
            tooltip: 'رجوع',
            onPressed: () => Navigator.of(context).maybePop(),
            // chevron-forward points right; in RTL "back" points right too.
            icon: Transform.flip(flipX: true, child: NpIcon('chevron_forward', size: 22, color: c.textSecondary)),
          ),
      ]),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) =>
      SizedBox(width: double.infinity, child: Text(text, style: T.titleS(context.np.textPrimary)));
}

enum NpButtonKind { primary, secondary }

/// Button (h 40, radius md). RTL: the leading icon sits on the right of the label.
class NpButton extends StatelessWidget {
  final String label;
  final String? icon;
  final VoidCallback? onPressed;
  final NpButtonKind kind;
  final bool busy;
  const NpButton(this.label, {super.key, this.icon, this.onPressed, this.kind = NpButtonKind.primary, this.busy = false});
  const NpButton.secondary(this.label, {super.key, this.icon, this.onPressed, this.busy = false})
      : kind = NpButtonKind.secondary;

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final primary = kind == NpButtonKind.primary;
    final enabled = onPressed != null && !busy;
    final fg = primary ? c.textOnAccent : c.textPrimary;
    final bg = primary ? c.accent : c.bgSurface;
    final br = BorderRadius.circular(Rad.md);
    return Opacity(
      opacity: enabled || busy ? 1 : 0.5,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: br,
          side: primary ? BorderSide.none : BorderSide(color: c.borderStrong),
        ),
        child: InkWell(
          borderRadius: br,
          onTap: enabled ? onPressed : null,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: Sp.md),
            alignment: Alignment.center,
            // Scale down rather than truncate on narrow phones.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (busy)
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
                else if (icon != null)
                  NpIcon(icon!, size: 18, color: fg),
                if (busy || icon != null) const SizedBox(width: Sp.sm),
                Text(label, style: T.labelM(fg), maxLines: 1),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Signature "Pulse ring": colour + verdict carry the judgment, score is secondary.
class PulseRing extends StatelessWidget {
  final int? score; // null => "—"
  final Level level;
  final double size;
  const PulseRing({super.key, required this.score, required this.level, this.size = 168});

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final p = level.palette(context);
    final glow = size * 120 / 168;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: (score ?? 0) / 100),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(
          painter: _RingPainter(v, p.solid, c.track, size * 14 / 168),
          child: Center(
            child: Container(
              width: glow,
              height: glow,
              decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(score == null ? '—' : '$score', style: T.metricL(c.textPrimary)),
                Text('من 100', style: T.labelS(c.textTertiary)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double pct;
  final Color color, track;
  final double stroke;
  _RingPainter(this.pct, this.color, this.track, this.stroke);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final bg = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, 2 * pi, false, bg);
    if (pct > 0) {
      final fg = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      // Fills counter-clockwise from 12 o'clock — reads naturally in RTL.
      canvas.drawArc(rect, -pi / 2, -2 * pi * pct, false, fg);
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.pct != pct || o.color != color || o.track != track;
}

/// Status pill: always word + dot (never colour alone).
class StatusPill extends StatelessWidget {
  final Level level;
  final String? label;
  const StatusPill(this.level, {super.key, this.label});
  @override
  Widget build(BuildContext context) {
    final p = level.palette(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: 5),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(Rad.full)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: p.solid, shape: BoxShape.circle)),
        const SizedBox(width: Sp.sm),
        Text(label ?? level.word, style: T.labelS(p.text)),
      ]),
    );
  }
}

/// Metric tile: coloured key + label, number + unit, plain-language verdict.
class MetricTile extends StatelessWidget {
  final String label, value, unit, verdict, icon;
  final Color keyColor;
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.verdict,
    required this.keyColor,
    required this.icon,
  });
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    return NpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(color: keyColor, borderRadius: BorderRadius.circular(6)),
            alignment: Alignment.center,
            child: NpIcon(icon, size: 14, color: Colors.white),
          ),
          const SizedBox(width: Sp.sm),
          Text(label, style: T.labelS(c.textSecondary)),
        ]),
        const SizedBox(height: Sp.sm),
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
                  child: Text(value, style: T.metricL(c.textPrimary)),
                ),
              ),
              const SizedBox(width: 6),
              Text(unit, style: T.monoCaption(c.textTertiary)),
            ],
          ),
        ),
        const SizedBox(height: Sp.sm),
        Text(verdict, style: T.bodyS(c.textSecondary)),
      ]),
    );
  }
}

/// 4-step Wi‑Fi signal indicator (bars grow right-to-left visually = LTR order).
class SignalBars extends StatelessWidget {
  final int level; // 0..4
  final Color color;
  const SignalBars({super.key, required this.level, required this.color});
  @override
  Widget build(BuildContext context) {
    final track = context.np.track;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(4, (i) {
          return Container(
            margin: EdgeInsets.only(left: i == 0 ? 0 : 2),
            width: 5,
            height: 8.0 + i * 4,
            decoration: BoxDecoration(color: i < level ? color : track, borderRadius: BorderRadius.circular(1.5)),
          );
        }),
      ),
    );
  }
}

/// Horizontal 4-segment strength meter (fills from the right in RTL).
class StrengthMeter extends StatelessWidget {
  final int filled; // 0..4
  final Color color;
  const StrengthMeter({super.key, required this.filled, required this.color});
  @override
  Widget build(BuildContext context) {
    final track = context.np.track;
    return Row(
      children: List.generate(4, (i) {
        return Expanded(
          child: Container(
            margin: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 5),
            height: 8,
            decoration: BoxDecoration(color: i < filled ? color : track, borderRadius: BorderRadius.circular(3)),
          ),
        );
      }),
    );
  }
}

/// Thin progress meter that fills from the right (RTL start).
class Meter extends StatelessWidget {
  final double value; // 0..1
  final Color color;
  final double height;
  const Meter({super.key, required this.value, required this.color, this.height = 6});
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: Container(
        height: height,
        color: context.np.track,
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height / 2)),
          ),
        ),
      ),
    );
  }
}

/// Capability tag: honestly states who performs a step.
class CapabilityTag extends StatelessWidget {
  final bool inApp;
  const CapabilityTag({super.key, required this.inApp});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final fg = inApp ? c.textAccent : c.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: inApp ? c.accentSubtle : c.bgSubtle, borderRadius: BorderRadius.circular(Rad.full)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        NpIcon(inApp ? 'sparkle' : 'wrench', size: 14, color: fg),
        const SizedBox(width: 6),
        Text(inApp ? 'يتم داخل التطبيق' : 'خطوة يدوية', style: T.labelS(fg)),
      ]),
    );
  }
}

/// "الدليل:" evidence strip (label on the right, mono value after it).
class EvidenceStrip extends StatelessWidget {
  final String evidence;
  final String label;
  const EvidenceStrip(this.evidence, {super.key, this.label = 'الدليل:'});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: Sp.sm),
      decoration: BoxDecoration(color: c.bgSubtle, borderRadius: BorderRadius.circular(Rad.md)),
      child: Row(children: [
        Text(label, style: T.labelS(c.textTertiary)),
        const SizedBox(width: Sp.sm),
        Expanded(
          child: Text(evidence,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: T.monoCaption(c.textPrimary)),
        ),
      ]),
    );
  }
}

/// Small rounded mono chip (e.g. "loss 0 → 6%").
class MonoChip extends StatelessWidget {
  final String text;
  const MonoChip(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: c.bgSubtle, borderRadius: BorderRadius.circular(Rad.full)),
      child: Text(text, textDirection: TextDirection.ltr, style: T.monoCaption(c.textPrimary)),
    );
  }
}

/// Square icon badge (36/40/44) on a tinted surface.
class IconBadge extends StatelessWidget {
  final String icon;
  final Color bg, fg;
  final double size, iconSize, radius;
  const IconBadge(this.icon, {super.key, required this.bg, required this.fg, this.size = 36, this.iconSize = 18, this.radius = 10});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(radius)),
        alignment: Alignment.center,
        child: NpIcon(icon, size: iconSize, color: fg),
      );
}

/// Three-option period switcher.
class SegmentedControl extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  const SegmentedControl({super.key, required this.labels, required this.selected, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.bgSubtle, borderRadius: BorderRadius.circular(Rad.md)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 32,
              constraints: const BoxConstraints(minWidth: 64),
              padding: const EdgeInsets.symmetric(horizontal: Sp.md),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == selected ? c.bgSurfaceRaised : Colors.transparent,
                borderRadius: BorderRadius.circular(Rad.sm),
                boxShadow: i == selected ? const [BoxShadow(color: Color(0x14171712), blurRadius: 3, offset: Offset(0, 1))] : null,
              ),
              child: Text(labels[i], style: T.labelS(i == selected ? c.textPrimary : c.textSecondary)),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Inline empty / permission state inside a card.
class NoticeCard extends StatelessWidget {
  final String icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;
  const NoticeCard({super.key, required this.icon, required this.title, required this.body, this.actionLabel, this.onAction});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    return NpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(icon, bg: c.accentSubtle, fg: c.textAccent, size: 40, iconSize: 20, radius: Rad.md),
          const SizedBox(width: Sp.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: T.titleS(c.textPrimary)),
              const SizedBox(height: 2),
              Text(body, style: T.bodyM(c.textSecondary)),
            ]),
          ),
        ]),
        if (actionLabel != null) ...[
          const SizedBox(height: Sp.lg),
          Align(alignment: AlignmentDirectional.centerEnd, child: NpButton(actionLabel!, onPressed: onAction)),
        ],
      ]),
    );
  }
}

/// Bottom sheet listing numbered manual steps.
Future<void> showStepsSheet(BuildContext context, String title, List<String> steps) {
  final c = context.np;
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Sp.x2, 0, Sp.x2, Sp.x2),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: T.titleS(c.textPrimary)),
          const SizedBox(height: Sp.xs),
          const CapabilityTag(inApp: false),
          const SizedBox(height: Sp.lg),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: Sp.md),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c.accentSubtle, shape: BoxShape.circle),
                  child: Text('${i + 1}', style: T.metricS(c.textAccent)),
                ),
                const SizedBox(width: Sp.md),
                Expanded(child: Text(steps[i], style: T.bodyM(c.textPrimary))),
              ]),
            ),
          const SizedBox(height: Sp.sm),
          SizedBox(width: double.infinity, child: NpButton.secondary('تم', onPressed: () => Navigator.pop(ctx))),
        ]),
      ),
    ),
  );
}
