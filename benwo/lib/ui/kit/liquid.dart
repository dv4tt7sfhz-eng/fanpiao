// 液态玻璃（iOS 26 那种）：用着色器把背后的画面在边缘折射、加彩边和高光；
// 手机不支持（老的 Skia 渲染）时退回到「模糊 + 提饱和度」。
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

class LiquidGlass extends StatefulWidget {
  final Widget child;
  final double radius;
  final double bend;
  final EdgeInsetsGeometry padding;
  const LiquidGlass({super.key, required this.child, this.radius = 30, this.bend = 14, this.padding = EdgeInsets.zero});

  static ui.FragmentProgram? _program;
  static bool _loading = false;
  static Future<void> load() async {
    if (_program != null || _loading) return;
    _loading = true;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag');
    } catch (_) {}
  }

  @override
  State<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends State<LiquidGlass> {
  final key = GlobalKey();
  Rect? rect;

  @override
  void initState() {
    super.initState();
    LiquidGlass.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _measure() {
    final b = key.currentContext?.findRenderObject() as RenderBox?;
    if (b == null || !b.hasSize) return;
    final r = b.localToGlobal(Offset.zero) & b.size;
    if (r != rect && mounted) setState(() => rect = r);
  }

  ui.ImageFilter _filter(double dpr) {
    final fallback = ui.ImageFilter.compose(
      outer: const ui.ColorFilter.matrix([
        1.25, -0.15, -0.1, 0, 6, //
        -0.08, 1.2, -0.12, 0, 6, //
        -0.1, -0.15, 1.25, 0, 6, //
        0, 0, 0, 1, 0,
      ]),
      inner: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
    );
    final p = LiquidGlass._program, r = rect;
    if (p == null || r == null) return fallback;
    try {
      final s = p.fragmentShader()
        ..setFloat(2, r.left * dpr)
        ..setFloat(3, r.top * dpr)
        ..setFloat(4, r.width * dpr)
        ..setFloat(5, r.height * dpr)
        ..setFloat(6, widget.radius * dpr)
        ..setFloat(7, widget.bend * dpr);
      return ui.ImageFilter.compose(outer: ui.ImageFilter.shader(s), inner: ui.ImageFilter.blur(sigmaX: 1.5, sigmaY: 1.5));
    } catch (_) {
      return fallback;
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final t = Bw.of(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final shape = RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(widget.radius));
    return ClipRSuperellipse(
      key: key,
      borderRadius: BorderRadius.circular(widget.radius),
      child: BackdropFilter(
        filter: _filter(dpr),
        child: DecoratedBox(
          // 很淡的一层：深色模式下压一点暗、浅色模式下提一点亮，保证上面的字看得清
          decoration: ShapeDecoration(
            shape: shape,
            color: t.dark ? const Color(0x33000000) : const Color(0x40FFFFFF),
          ),
          position: DecorationPosition.background,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(widget.radius),
                side: BorderSide(color: Colors.white.withValues(alpha: t.dark ? 0.16 : 0.7), width: 0.8),
              ),
            ),
            position: DecorationPosition.foreground,
            child: Padding(padding: widget.padding, child: widget.child),
          ),
        ),
      ),
    );
  }
}
