// 专注计时环：GPT 渲染的两张玻璃环（不发光 / 整圈发光），按进度把「发光那张」一点点露出来，
// 所以进度条本身就是真的 3D 玻璃在发光。图还没到的时候用代码画的环。
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'depth.dart';
import 'tokens.dart';

class FocusRing extends StatelessWidget {
  final double progress; // 0~1：已经过去的比例
  final double size;
  final Widget? center;
  final Color color;
  const FocusRing({super.key, required this.progress, this.size = 280, this.center, this.color = kRed});

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    final base = Image.asset(
      asset3d('focus_ring'),
      width: size,
      height: size,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => CustomPaint(size: Size.square(size), painter: _RingPainter(null, color, Bw.of(context).dark)),
    );
    final glow = Image.asset(
      asset3d('focus_ring_glow'),
      width: size,
      height: size,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => CustomPaint(size: Size.square(size), painter: _RingPainter(1, color, Bw.of(context).dark, glowOnly: true)),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        base,
        if (p > 0)
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => SweepGradient(
              transform: const GradientRotation(-math.pi / 2),
              colors: const [Colors.white, Colors.white, Colors.transparent, Colors.transparent],
              stops: [0, p, math.min(1, p + 0.002), 1],
            ).createShader(r),
            child: glow,
          ),
        ?center,
      ]),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double? progress;
  final Color color;
  final bool dark;
  final bool glowOnly;
  _RingPainter(this.progress, this.color, this.dark, {this.glowOnly = false});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * 0.38;
    final w = size.width * 0.1;
    final rect = Rect.fromCircle(center: c, radius: r);
    if (!glowOnly) {
      // 玻璃环：半透明白 + 上亮下暗 + 一圈高光
      canvas.drawCircle(
        c.translate(0, w * 0.6),
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..color = const Color(0x1A6B2A12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [
            Colors.white.withValues(alpha: dark ? 0.22 : 0.85),
            (dark ? Colors.white : const Color(0xFFFFE3D8)).withValues(alpha: dark ? 0.08 : 0.55),
          ]),
      );
      canvas.drawArc(
        rect.deflate(w * 0.28),
        math.pi * 1.1,
        math.pi * 0.55,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * 0.16
          ..color = Colors.white.withValues(alpha: 0.9),
      );
    }
    final p = progress;
    if (p != null && p > 0) {
      final arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w * 0.62
        ..shader = SweepGradient(
          transform: const GradientRotation(-math.pi / 2),
          colors: [Color.lerp(color, Colors.white, 0.4)!, color, Color.lerp(color, Colors.white, 0.4)!],
        ).createShader(rect);
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * p,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..color = color.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
      canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * p, false, arc);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.dark != dark || old.color != color;
}
