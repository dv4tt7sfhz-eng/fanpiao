// 材质：喷砂钛、发黑的金属、纸。用真的贴图铺，再加一道会跟着倾斜移动的反光和倒角。
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'scene.dart';
import 'tokens.dart';

enum Stuff { titanium, dark, paper }

class Metal extends StatefulWidget {
  final Stuff stuff;
  final ShapeBorder shape;
  final Widget? child;
  final double opacity;
  /// 进度：0 到 1，左边这一截颜色深一点（「什么都不按就开始」）
  final double fill;
  final bool lively;
  const Metal({super.key, this.stuff = Stuff.titanium, this.shape = const StadiumBorder(), this.child, this.opacity = 1, this.fill = 0, this.lively = true});

  @override
  State<Metal> createState() => _MetalState();
}

class _MetalState extends State<Metal> {
  ui.Image? img;

  @override
  void initState() {
    super.initState();
    final key = 'tex/${widget.stuff.name}.webp';
    img = Art.image(key);
    if (img == null) {
      Art.load(key).then((i) {
        if (mounted && i != null) setState(() => img = i);
      });
    }
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _MetalPainter(widget.stuff, widget.shape, img, widget.opacity, widget.fill, widget.lively),
        child: widget.child,
      );
}

class _MetalPainter extends CustomPainter {
  final Stuff stuff;
  final ShapeBorder shape;
  final ui.Image? img;
  final double opacity, fill;
  final bool lively;
  _MetalPainter(this.stuff, this.shape, this.img, this.opacity, this.fill, this.lively) : super(repaint: lively ? Art.pulse : null);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final path = shape.getOuterPath(r);
    canvas.save();
    canvas.clipPath(path);
    final base = switch (stuff) { Stuff.titanium => kSilver, Stuff.dark => const [Color(0xFF1D2024), Color(0xFF131518)], Stuff.paper => const [Color(0xFFEFEBE3), Color(0xFFE6E1D6)] };
    canvas.drawRect(r, Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [base[0].withValues(alpha: opacity), base[1].withValues(alpha: opacity)]));
    final i = img;
    if (i != null) {
      final k = stuff == Stuff.paper ? 0.62 : 0.5;
      final m = Float64List.fromList([k, 0, 0, 0, 0, k, 0, 0, 0, 0, 1, 0, -40, -30, 0, 1]);
      canvas.drawRect(
          r,
          Paint()
            ..shader = ImageShader(i, TileMode.mirror, TileMode.mirror, m, filterQuality: FilterQuality.medium)
            ..color = Color.fromRGBO(0, 0, 0, stuff == Stuff.dark ? opacity * 0.55 : 1));
    }
    if (stuff == Stuff.titanium) {
      // 上亮下暗：表面微微鼓起来
      canvas.drawRect(
          r,
          Paint()
            ..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, const [Color(0x73FFFFFF), Color(0x1FFFFFFF), Color(0x00000000), Color(0x2B0B0E12)], const [0, 0.32, 0.55, 1]));
      // 一道窄反光，跟着倾斜走，也自己慢慢扫
      final x = 0.5 + Tilt.now.dx * 0.55 + (lively ? math.sin(SceneClock.t * 0.23) * 0.42 : -0.2);
      final cx = r.width * x, w = math.max(r.width * 0.22, 46.0);
      canvas.drawRect(
          r, Paint()..shader = ui.Gradient.linear(Offset(cx - w, 0), Offset(cx + w, r.height), const [Color(0x00FFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)], const [0, 0.5, 1]));
      if (fill > 0) canvas.drawRect(Rect.fromLTWH(0, 0, r.width * fill, r.height), Paint()..color = const Color(0x4D3D5364));
    }
    canvas.restore();
    // 倒角：上沿接光，下沿落影
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = ui.Gradient.linear(
          r.topCenter,
          r.bottomCenter,
          stuff == Stuff.titanium
              ? const [Color(0xE6FFFFFF), Color(0x33FFFFFF), Color(0x66000000)]
              : (stuff == Stuff.dark ? const [Color(0x40FFFFFF), Color(0x14FFFFFF), Color(0x0FFFFFFF)] : const [Color(0x99FFFFFF), Color(0x22FFFFFF), Color(0x33000000)]),
          const [0, 0.5, 1]);
    canvas.drawPath(shape.getOuterPath(r.deflate(0.5)), edge);
  }

  @override
  bool shouldRepaint(_MetalPainter o) => o.img != img || o.fill != fill || o.opacity != opacity || o.stuff != stuff || o.lively != lively;
}
