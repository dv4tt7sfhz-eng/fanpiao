// 沉浸页：画面铺满，字很少。专注中、留白、冲浪、换路页都用它。
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'scene.dart';
import 'scene_page.dart';
import 'tokens.dart';
import 'trip.dart';

/// 一根发光的细线：走到哪亮到哪，头上有一颗亮点
class ThinLine extends StatelessWidget {
  final double value;
  const ThinLine(this.value, {super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.isNaN ? 0 : value.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOut,
        builder: (_, v, _) => CustomPaint(size: const Size(double.infinity, 14), painter: _LinePainter(v)),
      );
}

class _LinePainter extends CustomPainter {
  final double v;
  _LinePainter(this.v);
  @override
  void paint(Canvas canvas, Size s) {
    final y = s.height / 2, x = 5 + (s.width - 10) * v;
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2;
    canvas.drawLine(Offset(1, y), Offset(s.width - 1, y), p..color = const Color(0x33FFFFFF));
    canvas.drawLine(Offset(1, y), Offset(x, y), p..color = const Color(0xE6FFFFFF));
    canvas.drawCircle(Offset(x, y), 7, Paint()..color = const Color(0x40DFF1FB)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    canvas.drawCircle(Offset(x, y), 3.4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.v != v;
}

/// 跟着呼吸的圈：0 收，1 放
class BreathRing extends StatelessWidget {
  final double k;
  final String text;
  final double size;
  const BreathRing(this.k, {super.key, this.text = '', this.size = 236});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(child: CustomPaint(painter: _RingPaint(k))),
          Text(text, style: Tx.title2.copyWith(color: Bw.of(context).ink, fontWeight: FontWeight.w500, letterSpacing: 4, shadows: kOnScene)),
        ]),
      );
}

class _RingPaint extends CustomPainter {
  final double k;
  _RingPaint(this.k);
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.shortestSide / 2 * (0.56 + 0.40 * k);
    canvas.drawCircle(c, r, Paint()..color = Color.fromRGBO(210, 230, 242, 0.05 + 0.06 * k));
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
          ..color = Color.fromRGBO(223, 241, 251, 0.10 + 0.22 * k));
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = const Color(0xE6FFFFFF));
  }

  @override
  bool shouldRepaint(_RingPaint o) => o.k != k;
}

class StagePage extends StatelessWidget {
  final String scene;
  final String title;
  final SceneControl? control;
  /// 正中的大东西（计时、呼吸圈）
  final Widget? center;
  /// 底下的几样
  final List<Widget> children;
  final VoidCallback? onBack;
  /// 大东西放在屏幕多高的地方（下沿）
  final double anchor;
  const StagePage({super.key, required this.scene, required this.title, this.control, this.center, this.children = const [], this.onBack, this.anchor = 0.70});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final size = MediaQuery.sizeOf(context), pad = MediaQuery.paddingOf(context);
    final wide = size.width >= R.wide;
    if (wide && !sceneTable.containsKey('${scene}_w')) {
      return ScenePage(scene: scene, title: title, control: control, children: [if (center != null) Center(child: Padding(padding: const EdgeInsets.only(bottom: 26), child: center)), ...children]);
    }
    final can = ModalRoute.of(context)?.canPop ?? false;
    final behind = TripBehind.of(context);
    return Scaffold(
      backgroundColor: behind ? Colors.transparent : t.canvas,
      body: Stack(fit: StackFit.expand, children: [
        if (behind)
          IgnorePointer(
            child: DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(begin: wide ? Alignment.centerLeft : Alignment.topCenter, end: wide ? Alignment.centerRight : Alignment.bottomCenter, stops: const [0.40, 0.78], colors: [t.canvas.withValues(alpha: 0), t.canvas.withValues(alpha: 0.82)]))),
          )
        else
          SceneView(scene, control: control),
        Align(
          alignment: wide ? Alignment.centerRight : Alignment.topCenter,
          child: SizedBox(
            width: wide ? 520 : null,
            child: ListView(
              padding: EdgeInsets.fromLTRB(R.page + 4, 0, wide ? 64 : R.page + 4, 28 + pad.bottom),
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: math.max(size.height * anchor, 320)),
                  child: Align(alignment: Alignment.bottomCenter, heightFactor: 1, child: Padding(padding: EdgeInsets.only(top: pad.top + 80, bottom: 18), child: center)),
                ),
                ...children,
              ],
            ),
          ),
        ),
        Positioned(
          top: pad.top + (wide ? 24 : 6),
          left: wide ? 24 : 14,
          right: wide ? 24 : 14,
          child: Row(children: [
            if (can || onBack != null) RoundGlass(CupertinoIcons.back, tip: '返回', onTap: onBack ?? () => Navigator.of(context).maybePop()) else const SizedBox(width: 44, height: 44),
            Expanded(child: Text(title, textAlign: wide ? TextAlign.left : TextAlign.center, style: Tx.headline.copyWith(color: t.ink, shadows: kOnScene, height: 1.2))),
            if (!wide) const SizedBox(width: 44),
          ]),
        ),
      ]),
    );
  }
}
