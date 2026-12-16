// 立体感：手机一歪，3D 物体和背景按不同深度挪动（视差），物体还会轻轻浮动、跟着转一点角度。
// 3D 物体是 GPT 用 Blender 建模渲染的透明图（assets/3d/），图还没到的时候用代码画的玻璃球顶上。
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'tokens.dart';

/// 手机倾斜的程度：x 左右、y 前后，范围 -1~1，已经去掉了「你平时拿手机的角度」
class Tilt {
  static final ValueNotifier<Offset> value = ValueNotifier(Offset.zero);
  static StreamSubscription<AccelerometerEvent>? _sub;
  static int _users = 0;
  static Offset? _neutral;
  static bool disabled = Platform.environment.containsKey('FLUTTER_TEST');

  static void retain() {
    if (_users++ == 0) _start();
  }

  static void release() {
    if (_users > 0 && --_users == 0) _stop();
  }

  static void _start() {
    if (disabled) return;
    try {
      _sub = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
        final cur = Offset((e.x / 9.81).clamp(-1.0, 1.0), (e.y / 9.81).clamp(-1.0, 1.0));
        _neutral ??= cur;
        // 「平时的角度」慢慢跟上，所以换个姿势拿手机，画面会自己回正
        _neutral = Offset.lerp(_neutral, cur, 0.012);
        final d = (cur - _neutral!) * 2.4;
        final target = Offset(d.dx.clamp(-1.0, 1.0), d.dy.clamp(-1.0, 1.0));
        value.value = Offset.lerp(value.value, target, 0.2)!;
      }, onError: (_) {}, cancelOnError: true);
    } catch (_) {}
  }

  static void _stop() {
    _sub?.cancel();
    _sub = null;
    _neutral = null;
    value.value = Offset.zero;
  }
}

/// 让一个页面在显示时打开倾斜感应、离开时关掉（省电）
mixin TiltUser<W extends StatefulWidget> on State<W> {
  @override
  void initState() {
    super.initState();
    Tilt.retain();
  }

  @override
  void dispose() {
    Tilt.release();
    super.dispose();
  }
}

/// 视差：depth 越大，手机歪的时候挪得越多（看起来离你越近）
class Parallax extends StatelessWidget {
  final double depth;
  final Widget child;
  const Parallax({super.key, required this.depth, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return ValueListenableBuilder<Offset>(
      valueListenable: Tilt.value,
      child: child,
      builder: (_, t, c) => Transform.translate(offset: Offset(-t.dx * depth, t.dy * depth * 0.6), child: c),
    );
  }
}

/// 3D 主视觉：Blender 渲染的透明图。会轻轻上下浮动，手机歪的时候跟着转一点、挪一点。
class Hero3D extends StatefulWidget {
  final String asset; // 例如 'today_orb_05'，对应 assets/3d/today_orb_05.webp
  final double size;
  final double depth;
  final bool float;
  final VoidCallback? onTap;
  final Widget? fallback;
  final Color glow;
  const Hero3D(this.asset, {super.key, this.size = 200, this.depth = 14, this.float = true, this.onTap, this.fallback, this.glow = kRed});

  @override
  State<Hero3D> createState() => _Hero3DState();
}

class _Hero3DState extends State<Hero3D> with SingleTickerProviderStateMixin {
  late final AnimationController f = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void initState() {
    super.initState();
    Tilt.retain();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.float && !still && !Tilt.disabled) {
      if (!f.isAnimating) f.repeat();
    } else {
      f.stop();
    }
  }

  @override
  void dispose() {
    f.dispose();
    Tilt.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final img = Image.asset(
      asset3d(widget.asset),
      width: s,
      height: s,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => widget.fallback ?? GlassOrb(size: s * 0.78, fill: null),
    );
    Widget body = SizedBox(
      width: s,
      height: s,
      child: Stack(alignment: Alignment.center, children: [
        // 物体背后一团很淡的暖光，让它「浮」在页面上
        IgnorePointer(
          child: Container(
            width: s * 0.9,
            height: s * 0.9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [widget.glow.withValues(alpha: 0.16), widget.glow.withValues(alpha: 0)]),
            ),
          ),
        ),
        img,
      ]),
    );
    body = AnimatedBuilder(
      animation: Listenable.merge([f, Tilt.value]),
      child: body,
      builder: (_, child) {
        final t = Tilt.value.value;
        final bob = math.sin(f.value * 2 * math.pi) * s * 0.018;
        final m = Matrix4.identity()
          ..setEntry(3, 2, 0.0011)
          ..rotateY(t.dx * 0.16)
          ..rotateX(t.dy * 0.12);
        return Transform.translate(
          offset: Offset(-t.dx * widget.depth, t.dy * widget.depth * 0.6 + bob),
          child: Transform(alignment: Alignment.center, transform: m, child: child),
        );
      },
    );
    if (widget.onTap != null) body = GestureDetector(onTap: widget.onTap, child: body);
    return body;
  }
}

String asset3d(String name) => 'assets/3d/$name.webp';

/// 小 3D 图标（入口用）：assets/3d/icons/名字.webp；图还没有时用玻璃圆片 + 线条图标
class Icon3D extends StatelessWidget {
  final String name;
  final IconData fallback;
  final double size;
  final Color color;
  const Icon3D(this.name, {super.key, required this.fallback, this.size = 44, this.color = kRed});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/3d/icons/$name.webp',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => GlassToken(icon: fallback, size: size, color: color),
      );
}

/// 代码画的玻璃圆片 + 图标（3D 图标还没到时的替身，也用在列表里）
class GlassToken extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color color;
  const GlassToken({super.key, required this.icon, this.size = 44, this.color = kRed});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(size * 0.32)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, Colors.white, t.dark ? 0.15 : 0.82)!, Color.lerp(color, Colors.white, t.dark ? 0.35 : 0.64)!],
        ),
        shadows: [BoxShadow(color: color.withValues(alpha: 0.22), blurRadius: 12, offset: const Offset(0, 5), spreadRadius: -3)],
      ),
      foregroundDecoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(size * 0.32),
          side: BorderSide(color: Colors.white.withValues(alpha: t.dark ? 0.25 : 0.85), width: 1),
        ),
      ),
      child: Icon(icon, size: size * 0.5, color: t.dark ? Colors.white : color),
    );
  }
}

/// 代码画的玻璃球（3D 图没到时的替身；fill 给数字时，球里有橙色液体到这个高度）
class GlassOrb extends StatelessWidget {
  final double size;
  final double? fill;
  const GlassOrb({super.key, required this.size, this.fill});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _OrbPainter(fill, Bw.of(context).dark));
}

class _OrbPainter extends CustomPainter {
  final double? fill;
  final bool dark;
  _OrbPainter(this.fill, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final ball = Rect.fromCircle(center: c, radius: r);
    // 接触阴影
    canvas.drawOval(
      Rect.fromCenter(center: Offset(r, size.height * 0.98), width: r * 1.3, height: r * 0.18),
      Paint()
        ..color = const Color(0x336B2A12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    // 玻璃本体（淡）
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.radial(c.translate(-r * 0.3, -r * 0.35), r * 1.25, [
          Colors.white.withValues(alpha: dark ? 0.18 : 0.75),
          const Color(0xFFFFE2D6).withValues(alpha: dark ? 0.10 : 0.35),
          const Color(0xFFFFB79C).withValues(alpha: dark ? 0.12 : 0.28),
        ], [0, 0.7, 1]),
    );
    // 液体 / 发光内核
    final lvl = fill;
    canvas.save();
    canvas.clipPath(Path()..addOval(ball.deflate(r * 0.06)));
    if (lvl == null) {
      canvas.drawCircle(
        c.translate(0, r * 0.05),
        r * 0.62,
        Paint()..shader = ui.Gradient.radial(c.translate(0, r * 0.05), r * 0.62, [const Color(0xFFFF8A5C), kRed.withValues(alpha: 0.85), kRed.withValues(alpha: 0)], [0, 0.55, 1]),
      );
    } else {
      final top = size.height * (0.94 - 0.88 * lvl.clamp(0.0, 1.0));
      final liquid = Rect.fromLTRB(0, top, size.width, size.height);
      canvas.drawRect(
        liquid,
        Paint()..shader = ui.Gradient.linear(liquid.topCenter, liquid.bottomCenter, [const Color(0xFFFF7A4D), kRed, const Color(0xFFD93A12)], [0, 0.4, 1]),
      );
      canvas.drawOval(Rect.fromLTRB(r * 0.08, top - r * 0.06, size.width - r * 0.08, top + r * 0.06), Paint()..color = const Color(0xFFFFA07A));
    }
    canvas.restore();
    // 高光和边缘
    canvas.drawOval(
      Rect.fromLTWH(r * 0.32, r * 0.18, r * 0.62, r * 0.36),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, r * 0.18), Offset(0, r * 0.54), [Colors.white.withValues(alpha: 0.85), Colors.white.withValues(alpha: 0)]),
    );
    canvas.drawCircle(
      c,
      r - 0.75,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = ui.Gradient.linear(ball.topLeft, ball.bottomRight, [Colors.white.withValues(alpha: 0.95), Colors.white.withValues(alpha: 0.15)]),
    );
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.fill != fill || old.dark != dark;
}
