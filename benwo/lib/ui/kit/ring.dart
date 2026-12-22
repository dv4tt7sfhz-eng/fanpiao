// 专注计时环：钛灰底环 + 银色进度。
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

class FocusRing extends StatelessWidget {
  final double progress; // 0~1：已经过去的比例
  final double size;
  final Widget? center;
  final Color color;
  const FocusRing({super.key, required this.progress, this.size = 280, this.center, this.color = kAccent});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(progress.clamp(0.0, 1.0), color, Bw.of(context).fill),
          child: Center(child: center),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color, track;
  _RingPainter(this.progress, this.color, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * 0.035;
    final rect = Offset.zero & size;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect.deflate(w), 0, 2 * math.pi, false, p..color = track);
    if (progress > 0) canvas.drawArc(rect.deflate(w), -math.pi / 2, 2 * math.pi * progress, false, p..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color;
}
