// 做一件事的时候：灯球浮在湖上，字很少。专注中、听雨、留白、冲浪都用它。
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'lamp.dart';
import 'page.dart';
import 'scene_page.dart';
import 'tokens.dart';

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
    canvas.drawCircle(Offset(x, y), 7, Paint()..color = const Color(0x40FFFFFF)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    canvas.drawCircle(Offset(x, y), 3.4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.v != v;
}

class StagePage extends StatefulWidget {
  final String title;

  /// 印在灯球上的字（吸气、呼气）
  final String ball;

  /// 灯球下面的大东西（计时）
  final Widget? center;

  /// 底下的几样
  final List<Widget> children;
  final VoidCallback? onBack;

  /// 灯球慢慢呼吸：吸 4 秒多，呼 5 秒多
  final bool calm;
  const StagePage({super.key, required this.title, this.calm = false, this.ball = '', this.center, this.children = const [], this.onBack});
  @override
  State<StagePage> createState() => _StagePageState();
}

class _StagePageState extends State<StagePage> {
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    scroll.addListener(() {
      if (mounted && LampStage.of(context) && (ModalRoute.of(context)?.isCurrent ?? true)) Lamp.me.scrolled(scroll.offset.clamp(-120.0, 600.0));
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Roomy(builder: _page);

  Widget _page(BuildContext context) {
    final t = Bw.of(context), size = MediaQuery.sizeOf(context), pad = MediaQuery.paddingOf(context);
    final can = ModalRoute.of(context)?.canPop ?? false;
    // 和 Lamp.aim 里 run 的位置一样
    final y = size.height * 0.34, r = math.min(size.width * 0.34, size.height * 0.19), side = math.max(R.page + 4, (size.width - (isTablet(context) ? 600 : 520)) / 2);
    Lamp.me.calm = widget.calm;
    return LampSpot(
      Spot.run,
      child: Scaffold(
        backgroundColor: LampStage.of(context) ? Colors.transparent : t.canvas,
        body: Stack(fit: StackFit.expand, children: [
          ListView(
            controller: scroll,
            padding: EdgeInsets.fromLTRB(side, 0, side, 28 + pad.bottom),
            children: [
              SizedBox(
                height: y + r * 1.5,
                child: widget.ball.isEmpty
                    ? null
                    : Padding(
                        padding: EdgeInsets.only(top: y - 18),
                        child: Align(alignment: Alignment.topCenter, child: Text(widget.ball, style: Tx.title2.copyWith(color: const Color(0xFF2A2D31), height: 36 / 22, fontWeight: FontWeight.w500, letterSpacing: 4))),
                      ),
              ),
              if (widget.center != null) Padding(padding: const EdgeInsets.only(bottom: 18), child: Center(child: widget.center)),
              ...widget.children,
            ],
          ),
          Positioned(
            top: pad.top + 12,
            left: 14,
            right: 14,
            child: Row(children: [
              if (can || widget.onBack != null) RoundGlass(CupertinoIcons.back, tip: '返回', onTap: widget.onBack ?? () => Navigator.of(context).maybePop()) else const SizedBox(width: 46, height: 46),
              Expanded(child: Text(widget.title, textAlign: TextAlign.center, style: Tx.headline.copyWith(color: t.ink, shadows: kOnScene, height: 1.2))),
              const SizedBox(width: 46),
            ]),
          ),
        ]),
      ),
    );
  }
}
