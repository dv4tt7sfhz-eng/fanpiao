// 玻璃材质的部件：玻璃卡片、按下回弹、主按钮（橙色立体胶囊）、玻璃按钮、圆形玻璃按钮、小胶囊。
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

ShapeBorder squircle(double r) => RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(r));

/// 只画在形状「外面」的阴影：玻璃是半透明的，阴影要是透进来，卡片就会发灰发脏。
class OuterShadowPainter extends CustomPainter {
  final ShapeBorder shape;
  final List<BoxShadow> shadows;
  const OuterShadowPainter(this.shape, this.shadows);

  @override
  void paint(Canvas canvas, Size size) {
    if (shadows.isEmpty) return;
    final rect = Offset.zero & size;
    final body = shape.getOuterPath(rect);
    canvas.save();
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect.inflate(120))
      ..addPath(body, Offset.zero));
    for (final s in shadows) {
      final p = Paint()
        ..color = s.color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.blurSigma);
      canvas.drawPath(shape.getOuterPath(rect.inflate(s.spreadRadius)).shift(s.offset), p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(OuterShadowPainter old) => old.shape != shape || old.shadows != shadows;
}

/// 玻璃边缘：上沿一圈亮、往下渐渐消失的细描边；左上角再加一点柔和的反光（灯在左上方）
class GlassEdgePainter extends CustomPainter {
  final ShapeBorder shape;
  final Color top, bottom;
  final bool sheen;
  const GlassEdgePainter(this.shape, this.top, this.bottom, {this.sheen = true});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = shape.getOuterPath(rect.deflate(0.5));
    if (sheen) {
      canvas.save();
      canvas.clipPath(path);
      final glow = Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.18, -size.height * 0.1),
          size.longestSide * 0.75,
          [top.withValues(alpha: top.a * 0.22), top.withValues(alpha: 0)],
        );
      canvas.drawRect(rect, glow);
      canvas.restore();
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [top, bottom]);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(GlassEdgePainter old) => old.top != top || old.bottom != bottom || old.shape != shape;
}

/// 磨砂玻璃卡片：背后模糊 + 半透明白 + 边缘高光 + 外阴影。tint 可以给玻璃染一点颜色。
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? tint;
  final double blur;
  final bool shadow;
  final double? width;
  final bool grouped; // 同一页的卡片共用一次背景采样（快）；会盖在别的玻璃上面的（比如底部标签栏）要设 false
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = R.card,
    this.onTap,
    this.tint,
    this.blur = 22,
    this.shadow = true,
    this.width = double.infinity,
    this.grouped = true,
  });

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final shape = squircle(radius);
    final tint = this.tint;
    Widget body = DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: tint == null
              ? [t.glassTop, t.glassBottom]
              : [Color.alphaBlend(tint.withValues(alpha: t.dark ? 0.22 : 0.14), t.glassTop), Color.alphaBlend(tint.withValues(alpha: t.dark ? 0.16 : 0.10), t.glassBottom)],
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
    body = CustomPaint(foregroundPainter: GlassEdgePainter(shape, t.edgeTop, t.edgeBottom), child: body);
    body = ClipRSuperellipse(
      borderRadius: BorderRadius.circular(radius),
      child: blur <= 0
          ? body
          : grouped
              ? BackdropFilter.grouped(filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur), child: body)
              : BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur), child: body),
    );
    if (shadow) body = CustomPaint(painter: OuterShadowPainter(shape, t.cardShadows), child: body);
    if (width != null) body = SizedBox(width: width, child: body);
    if (onTap != null) body = Press(onTap: onTap, child: body);
    return body;
  }
}

/// 按下时缩小一点、松手弹回来（弹簧），顺便轻轻震一下
class Press extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  const Press({super.key, required this.child, this.onTap, this.onLongPress, this.scale = M.press, this.haptic = true});
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController.unbounded(vsync: this, value: 1);

  void _to(double v) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      c.value = v;
      return;
    }
    c.animateWith(SpringSimulation(M.spring, c.value, v, c.velocity));
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return Semantics(
      button: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _to(widget.scale) : null,
        onTapUp: enabled ? (_) => _to(1) : null,
        onTapCancel: enabled ? () => _to(1) : null,
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) HapticFeedback.lightImpact();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress,
        child: AnimatedBuilder(
          animation: c,
          builder: (_, child) => Transform.scale(scale: c.value, child: child),
          child: widget.child,
        ),
      ),
    );
  }
}

/// 主按钮：橙色立体胶囊（上亮下深的渐变 + 顶部一条高光 + 带颜色的投影）
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final double height;
  final Color color;
  const PrimaryButton(this.label, {super.key, this.onPressed, this.icon, this.expand = true, this.height = 52, this.color = kRed});

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    final light = Color.lerp(color, Colors.white, 0.28)!;
    final shape = const StadiumBorder();
    Widget content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, color: Colors.white, size: 20), const SizedBox(width: 8)],
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: 0.2)),
        ),
      ],
    );
    Widget b = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light, color]),
        shadows: on
            ? [
                BoxShadow(color: color.withValues(alpha: 0.38), blurRadius: 22, offset: const Offset(0, 10), spreadRadius: -6),
                BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 4, offset: const Offset(0, 1)),
              ]
            : const [],
      ),
      foregroundDecoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.center,
          colors: [Colors.white.withValues(alpha: 0.32), Colors.white.withValues(alpha: 0)],
        ),
      ),
      child: Center(child: content),
    );
    if (!on) b = Opacity(opacity: 0.45, child: b);
    return Press(onTap: onPressed, child: b);
  }
}

/// 玻璃按钮：半透明玻璃胶囊，文字用主色
class GlassButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final double height;
  final Color? color;
  const GlassButton(this.label, {super.key, this.onPressed, this.icon, this.expand = true, this.height = 50, this.color});

  @override
  Widget build(BuildContext context) {
    final fg = color ?? kRed;
    Widget b = SizedBox(
      height: height,
      child: Glass(
        radius: height / 2,
        blur: 18,
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Center(
          widthFactor: 1,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, color: fg, size: 19), const SizedBox(width: 7)],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
      ),
    );
    if (onPressed == null) b = Opacity(opacity: 0.45, child: b);
    return Press(onTap: onPressed, child: b);
  }
}

/// 圆形玻璃按钮（右上角的「我的」、加号这类）
class GlassCircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final String? tooltip;
  final Color? color;
  const GlassCircle({super.key, required this.icon, this.onTap, this.size = 42, this.tooltip, this.color});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    Widget b = SizedBox(
      width: size,
      height: size,
      child: Glass(radius: size / 2, padding: EdgeInsets.zero, blur: 16, child: Center(child: Icon(icon, size: size * 0.5, color: color ?? t.ink))),
    );
    if (tooltip != null) b = Tooltip(message: tooltip!, child: b);
    return Press(onTap: onTap, child: b);
  }
}

/// 小胶囊标签：比如「离截止 120 天」「25 分钟」
class Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? color;
  final bool filled;
  const Pill(this.text, {super.key, this.icon, this.color, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final c = color ?? t.ink2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: filled ? Colors.transparent : t.edgeTop.withValues(alpha: t.dark ? 0.2 : 0.9))),
        color: filled ? c.withValues(alpha: t.dark ? 0.24 : 0.12) : t.chip,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: c), const SizedBox(width: 4)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w600, color: c))),
      ]),
    );
  }
}
