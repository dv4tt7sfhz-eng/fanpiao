// 立体感：手机一歪，3D 物体和背景按不同深度挪动（视差），物体还会轻轻浮动、跟着转一点角度。
// 3D 物体是 GPT 用 Blender 建模渲染的透明图（assets/3d/），图还没到的时候用代码画的玻璃球顶上。
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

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
    final ren = renderFor(widget.asset);
    final sci = scifiFor(widget.asset);
    final img = ren != null
        ? Image.asset(ren, width: s, height: s, fit: BoxFit.contain, filterQuality: FilterQuality.medium, gaplessPlayback: true,
            errorBuilder: (_, _, _) => widget.fallback ?? GlassOrb(size: s * 0.78, fill: null))
        : sci == ''
        ? (widget.fallback ?? GlassOrb(size: s * 0.78, fill: null))
        : sci != null
            ? ScifiArt(sci, width: s, height: s)
            : Image.asset(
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
              gradient: RadialGradient(colors: [widget.glow.withValues(alpha: 0.0), widget.glow.withValues(alpha: 0)]),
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

/// 2.8 真 3D → 2.9.1 写实会动：Blender 建模 + 真材质贴图（木头、陶瓷、玻璃、苔藓）渲染的循环动图（assets/render/名字.webp，透明底）
String? renderFor(String old) {
  if (old.startsWith('today_orb_')) {
    // 2.9.1 会动的进度球只渲染了 0、2、4、6、8、10 六档（省安装包），单数往下取
    final n = int.tryParse(old.substring(10)) ?? 0;
    return 'assets/render/orb_${((n.clamp(0, 10) ~/ 2) * 2).toString().padLeft(2, '0')}.webp';
  }
  const m = {'blank_stones': 'stones', 'read_book': 'book', 'meet_bubbles': 'meet', 'urge_wave': 'wave'};
  final r = m[old];
  return r == null ? null : 'assets/render/$r.webp';
}

/// 2.7 科幻钛银：生成的大图（assets/scifi/名字.webp，黑底、下方渐隐到黑）
String scifi(String name) => 'assets/scifi/$name.webp';

/// 旧的橙色 3D 图 → 新的钛银大图。返回 '' 表示不用图、用代码画的替身（比如「今天」的进度球）
String? scifiFor(String old) {
  if (old.startsWith('today_orb')) return '';
  if (old.startsWith('growth_')) return 'growth';
  if (old.startsWith('guard_')) return 'guard';
  if (old.startsWith('focus_ring')) return 'focus';
  return const {
    'plan_steps': 'plan',
    'report_hourglass': 'report',
    'night_moon': 'night',
    'brain': 'brain',
  }[old];
}

/// 一张科幻大图，四周柔和地融进黑色背景（用在页面中间的主视觉、卡片里）
class ScifiArt extends StatelessWidget {
  final String name;
  final double? width, height;
  final Alignment alignment;
  final bool fade;
  const ScifiArt(this.name, {super.key, this.width, this.height, this.alignment = const Alignment(0, -0.45), this.fade = true});

  @override
  Widget build(BuildContext context) {
    Widget img = Image.asset(scifi(name),
        width: width, height: height, fit: BoxFit.cover, alignment: alignment, filterQuality: FilterQuality.medium, gaplessPlayback: true);
    if (!fade) return img;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const RadialGradient(radius: 0.62, colors: [Colors.white, Colors.white, Colors.transparent], stops: [0, 0.55, 1]).createShader(r),
      child: img,
    );
  }
}

/// 小 3D 图标（入口用）：2.7.1 起是扩散模型生成的钛银立体图标（assets/scifi/icons/名字.webp，透明底），
/// 深色浅色都用这套；图缺了才退回代码画的玻璃圆片 + 线条图标
class Icon3D extends StatelessWidget {
  final String name;
  final IconData fallback;
  final double size;
  final Color color;
  final bool tile; // 2.9.1：像 iPhone「设置」那样，图标放在一块彩色圆角方块上
  const Icon3D(this.name, {super.key, required this.fallback, this.size = 44, this.color = kRed, this.tile = true});

  @override
  Widget build(BuildContext context) {
    final c = color != kRed ? color : (kIconTint[name] ?? PageTint.of(context));
    final img = Image.asset(
      scifiIcon(name),
      width: tile ? size * 0.82 : size,
      height: tile ? size * 0.82 : size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => Icon(fallback, color: Colors.white, size: size * 0.55),
    );
    if (!tile) return img;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(size * 0.26)),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(c, Colors.white, 0.14)!, Color.lerp(c, Colors.black, 0.12)!]),
      ),
      child: img,
    );
  }
}

/// 每个图标默认的底色（和 iPhone 设置里差不多的配法）
const kIconTint = {
  'icon_apps': Ac.blue,
  'icon_book': Ac.orange,
  'icon_brain': Ac.pink,
  'icon_bubbles': Ac.green,
  'icon_calendar': Ac.red,
  'icon_chip': Ac.indigo,
  'icon_clock': Ac.indigo,
  'icon_cups': Ac.brown,
  'icon_focus': Ac.red,
  'icon_habit': Ac.green,
  'icon_hourglass': Ac.purple,
  'icon_idea': Ac.yellow,
  'icon_lock': Ac.blue,
  'icon_moon': Ac.indigo,
  'icon_pulse': Ac.red,
  'icon_review': Ac.orange,
  'icon_share': Ac.blue,
  'icon_shield': Ac.green,
  'icon_star': Ac.yellow,
  'icon_stones': Ac.mint,
  'icon_target': Ac.red,
  'icon_wave': Ac.cyan,
};

/// 生成的钛银图标、徽章：assets/scifi/icons/名字.webp
String scifiIcon(String name) => 'assets/scifi/icons/$name.webp';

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
          colors: t.dark
              ? [Color.alphaBlend(color.withValues(alpha: 0.20), const Color(0xFF1A1D23)), Color.alphaBlend(color.withValues(alpha: 0.06), const Color(0xFF0B0C10))]
              : [Color.lerp(color, Colors.white, 0.82)!, Color.lerp(color, Colors.white, 0.64)!],
        ),
        shadows: [BoxShadow(color: (t.dark ? Colors.black : color).withValues(alpha: t.dark ? 0.5 : 0.22), blurRadius: 12, offset: const Offset(0, 5), spreadRadius: -3)],
      ),
      foregroundDecoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(size * 0.32),
          side: BorderSide(color: (t.dark ? const Color(0xFFE5E5EA) : Colors.white).withValues(alpha: t.dark ? 0.28 : 0.85), width: 0.8),
        ),
      ),
      child: Icon(icon, size: size * 0.5, color: t.dark ? Color.lerp(color, Colors.white, 0.25) : color),
    );
  }
}

/// 进度球：两张生成图叠起来——空的玻璃球（orb_empty）打底，发光的满球（orb_full）从下往上露出 fill 那么高。
/// fill 为空时直接是整颗发光的球。（2.7.1 起不再用代码画渐变）
class GlassOrb extends StatelessWidget {
  final double size;
  final double? fill;
  const GlassOrb({super.key, required this.size, this.fill});

  @override
  Widget build(BuildContext context) {
    Widget img(String n) => Image.asset(scifi(n), width: size, height: size, fit: BoxFit.contain, filterQuality: FilterQuality.medium, gaplessPlayback: true);
    final lvl = fill;
    if (lvl == null) return SizedBox.square(dimension: size, child: img('orb_full'));
    // 球在图里大约占 4%~96% 的高度，液面按这个范围换算
    final h = (0.04 + 0.92 * lvl.clamp(0.0, 1.0));
    return SizedBox.square(
      dimension: size,
      child: Stack(fit: StackFit.expand, children: [
        img('orb_empty'),
        ClipRect(
          clipper: _BottomClip(h),
          child: img('orb_full'),
        ),
      ]),
    );
  }
}

class _BottomClip extends CustomClipper<Rect> {
  final double frac;
  const _BottomClip(this.frac);
  @override
  Rect getClip(Size s) => Rect.fromLTRB(0, s.height * (1 - frac), s.width, s.height);
  @override
  bool shouldReclip(_BottomClip old) => old.frac != frac;
}
