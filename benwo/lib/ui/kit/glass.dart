// 卡片和按钮：喷砂钛的卡片、按下回弹、拉丝银的主按钮、次要按钮、小胶囊。材质在 metal.dart。
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'metal.dart';
import 'tokens.dart';

ShapeBorder squircle(double r) => RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(r));

/// 卡片。tint 让这张卡稍微亮一点（用来突出正在进行的事）。
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? tint;
  final double? width;
  const Glass({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.radius = R.card, this.onTap, this.tint, this.width = double.infinity});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    Widget body = SizedBox(
      width: width,
      child: Metal(
        stuff: Stuff.dark,
        radius: radius,
        light: tint == null ? 1 : 1.22,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Material(type: MaterialType.transparency, child: Padding(padding: padding, child: DefaultTextStyle.merge(style: TextStyle(color: t.ink), child: child))),
        ),
      ),
    );
    if (onTap != null) body = Press(onTap: onTap, child: body);
    return body;
  }
}

/// 键盘也按得到：Tab 走到这里画一圈细的亮边，回车、空格就是点一下。用手指时看不见它
class KeyTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  /// 走到、离开的时候告诉一声；给了它就不画边（自己有别的样子）
  final ValueChanged<bool>? onReach;
  const KeyTap({super.key, required this.child, this.onTap, this.onReach});
  @override
  State<KeyTap> createState() => _KeyTapState();
}

class _KeyTapState extends State<KeyTap> {
  bool on = false;

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
        enabled: widget.onTap != null,
        mouseCursor: widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        onShowFocusHighlight: (v) => widget.onReach != null ? widget.onReach!(v) : setState(() => on = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap?.call())},
        child: CustomPaint(foregroundPainter: on ? const _Edge() : null, child: widget.child),
      );
}

class _Edge extends CustomPainter {
  const _Edge();
  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
      RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), Radius.circular(size.shortestSide > R.card * 2 ? R.card : size.shortestSide / 2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0x99FFFFFF));
  @override
  bool shouldRepaint(_Edge o) => false;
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

  void _tap() {
    if (widget.haptic) HapticFeedback.lightImpact();
    widget.onTap!();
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
        onTap: widget.onTap == null ? null : _tap,
        onLongPress: widget.onLongPress,
        child: AnimatedBuilder(
          animation: c,
          builder: (_, child) => Transform.scale(scale: c.value, child: child),
          child: KeyTap(onTap: widget.onTap == null ? null : _tap, child: widget.child),
        ),
      ),
    );
  }
}

/// 主按钮：拉丝银，深色字
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final double height;
  /// 到点自动开始的进度（0 到 1）
  final double fill;
  const PrimaryButton(this.label, {super.key, this.onPressed, this.icon, this.expand = true, this.height = 54, this.fill = 0});

  @override
  Widget build(BuildContext context) {
    Widget b = Metal(
      fill: fill,
      child: Container(
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, color: kOnAccent, size: 20), const SizedBox(width: 8)],
          Flexible(
            child: Text(label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kOnAccent, fontSize: 17, height: 1.3, fontWeight: FontWeight.w600, fontFamilyFallback: kFontFallback)),
          ),
        ],
      ),
    ));
    if (onPressed == null) b = Opacity(opacity: 0.35, child: b);
    return Press(onTap: onPressed, child: b);
  }
}

/// 次要按钮：暗的钛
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
    final fg = color ?? Bw.of(context).ink;
    Widget b = Metal(stuff: Stuff.dark, child: Container(
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, color: fg, size: 19), const SizedBox(width: 7)],
          Flexible(
            child: Text(label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: fg, fontSize: 16, height: 1.3, fontWeight: FontWeight.w600, fontFamilyFallback: kFontFallback)),
          ),
        ],
      ),
    ));
    if (onPressed == null) b = Opacity(opacity: 0.4, child: b);
    return Press(onTap: onPressed, child: b);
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
        shape: const StadiumBorder(),
        color: filled ? c.withValues(alpha: 0.18) : const Color(0x1AFFFFFF),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: c), const SizedBox(width: 4)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w600, color: c))),
      ]),
    );
  }
}
