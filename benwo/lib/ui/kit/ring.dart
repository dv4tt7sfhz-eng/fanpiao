// 专注计时环：2.9.1 改成苹果「健身」App 那样的彩色圆环（代码画，不发光）
// 所以进度条本身就是真的 3D 玻璃在发光。图还没到的时候用代码画的环。
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

class FocusRing extends StatelessWidget {
  final double progress; // 0~1：已经过去的比例
  final double size;
  final Widget? center;
  final Color? color;
  const FocusRing({super.key, required this.progress, this.size = 280, this.center, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color == null || color == kRed ? PageTint.of(context) : color!;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(size: Size.square(size), painter: _AppleRing(progress.clamp(0.0, 1.0), c)),
        ?center,
      ]),
    );
  }
}

/// 2.9.1 像「健身」App 的活动圆环：底下一圈同色的暗环，上面一段由深到浅的彩色弧，圆头
class _AppleRing extends CustomPainter {
  final double p;
  final Color c;
  _AppleRing(this.p, this.c);

  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero);
    final w = size.width * 0.11;
    final r = size.width / 2 - w / 2 - 2;
    final rect = Rect.fromCircle(center: ctr, radius: r);
    canvas.drawCircle(ctr, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = c.withValues(alpha: 0.22));
    if (p <= 0) return;
    final sweep = math.max(0.001, p) * 2 * math.pi;
    final dark = Color.lerp(c, Colors.black, 0.18)!, light = Color.lerp(c, Colors.white, 0.22)!;
    canvas.save();
    canvas.translate(ctr.dx, ctr.dy);
    canvas.rotate(-math.pi / 2);
    canvas.translate(-ctr.dx, -ctr.dy);
    canvas.drawArc(rect, 0, sweep, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(colors: [dark, light], stops: const [0, 1], endAngle: math.max(sweep, 0.01)).createShader(rect));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AppleRing o) => o.p != p || o.c != c;
}
