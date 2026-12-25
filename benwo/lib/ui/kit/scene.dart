// 会动的画面：每一张图都是同一个世界里的一个地方，用显卡实时画（雨、云海、静水、海、灯）。
// 着色器和参数表由 tool/scene/ 生成。着色器用不了时退回静止的图。
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'scene_table.dart';
import 'tokens.dart';

export 'scene_table.dart';

/// 图和着色器只读一次，全 App 共用
class Art {
  static final _img = <String, ui.Image>{};
  static final _img0 = <String, Future<ui.Image?>>{};
  static final _big = <String>[];
  static final _fx = <String, ui.FragmentProgram>{};
  static final _fx0 = <String, Future<ui.FragmentProgram?>>{};

  /// 画面每动一帧就加一：按钮上的反光跟着它走，画面停了反光也停
  static final pulse = ValueNotifier(0);

  static ui.Image? image(String key) => _img[key];
  static ui.FragmentProgram? program(String fx) => _fx[fx];

  /// path 相对 assets/，width 是解码宽度（小卡片不用解那么大）
  static Future<ui.Image?> load(String path, {int? width}) {
    final key = width == null ? path : '$path@$width';
    return _img0[key] ??= () async {
      try {
        final b = await rootBundle.load('assets/$path');
        final c = await ui.instantiateImageCodec(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes), targetWidth: width);
        final i = (await c.getNextFrame()).image;
        c.dispose();
        // 大图只留最近用过的几张，别把内存占满；正在用的画面自己拿着，不受影响
        if (path.startsWith('scene/') && !path.startsWith('scene/m/')) {
          _big.add(key);
          while (_big.length > 7) {
            final old = _big.removeAt(0);
            _img.remove(old);
            _img0.remove(old);
          }
        }
        return _img[key] = i;
      } catch (_) {
        _img0.remove(key);
        return null;
      }
    }();
  }

  static Future<ui.FragmentProgram?> fx(String name) => _fx0[name] ??= () async {
        try {
          return _fx[name] = await ui.FragmentProgram.fromAsset('shaders/scene_$name.frag');
        } catch (e) {
          debugPrint('着色器 $name 用不了：$e');
          return null;
        }
      }();
}

/// 倾斜：手机来自陀螺仪（原生发过来），电脑来自鼠标。-1 到 1，已经放慢
class Tilt {
  static final _target = ValueNotifier(Offset.zero);
  static Offset now = Offset.zero;
  static StreamSubscription? _sub;

  static void listen() {
    if (_sub != null || Platform.environment.containsKey('FLUTTER_TEST') || !(Platform.isIOS || Platform.isAndroid)) return;
    _sub = const EventChannel('benwo/tilt').receiveBroadcastStream().listen((e) {
      if (e is List && e.length > 1) _target.value = Offset((e[0] as num).toDouble().clamp(-1, 1), (e[1] as num).toDouble().clamp(-1, 1));
    }, onError: (_) {});
  }

  static void pointer(Offset p, Size s) => _target.value = Offset((p.dx / s.width * 2 - 1).clamp(-1, 1), (p.dy / s.height * 2 - 1).clamp(-1, 1));
  static double _at = 0;

  /// 一屏里有好几块画面时，每个时刻只走一步
  static void step() {
    final t = SceneClock.t, dt = (t - _at).clamp(0.0, 0.1);
    _at = t;
    now += (_target.value - now) * (1 - math.exp(-dt * 2.6));
  }
}

/// 一圈涟漪：位置（0 到 1）、出生时间、力度
class _Ring {
  final Offset at;
  final double born, power;
  _Ring(this.at, this.born, this.power);
}

/// 从外面控制一个画面：水面上点一下、亮灯、浪起来、换到下一个画面
class SceneControl extends ChangeNotifier {
  final _rings = <_Ring>[];
  double glow = 1, phase = 0, mix = 0, light = -1;
  void ripple([Offset at = const Offset(0.5, 0.47), double power = 1]) {
    _rings.insert(0, _Ring(at, SceneClock.t, power));
    if (_rings.length > 4) _rings.removeLast();
  }

  void set({double? glow, double? phase, double? mix, double? light}) {
    this.glow = glow ?? this.glow;
    this.phase = phase ?? this.phase;
    this.mix = mix ?? this.mix;
    this.light = light ?? this.light;
    notifyListeners();
  }
}

class SceneClock {
  static final _w = Stopwatch()..start();
  /// 测试和截图时固定住
  static double? fixed;
  static double get t => fixed ?? 9 + _w.elapsedMicroseconds / 1e6;
}

/// 画面放在哪：整屏、页面顶上、小卡片、宽屏左边一栏
enum SceneFit { full, hero, card, side }

class SceneView extends StatefulWidget {
  final String name;
  final SceneFit fit;
  final SceneControl? control;
  final bool play;
  /// 接下来的画面（静水推开以后露出来的那一张）
  final String? next;
  /// 「现在」：按钟点换白天黑夜。给一个时刻
  final DateTime? hour;
  final Color? ink;
  final List<double>? fade;
  final Offset? focus;
  /// 不从黑里淡入（接着上一张画面时用）
  final bool instant;
  const SceneView(this.name, {super.key, this.fit = SceneFit.full, this.control, this.play = true, this.next, this.hour, this.ink, this.fade, this.focus, this.instant = false});

  /// 关掉动画（省电、测试）：只画一帧
  static final stillness = ValueNotifier(Platform.environment.containsKey('FLUTTER_TEST'));
  static bool get still => stillness.value;

  /// 白天黑夜：返回 (图一, 图二, 混多少, 星星亮多少)
  static (String, String, double, double) sky(DateTime d) {
    final h = d.hour + d.minute / 60;
    double k(double a, double b) => ((h - a) / (b - a)).clamp(0.0, 1.0);
    if (h < 5) return ('now_night', 'now_night', 0, 1);
    if (h < 6.4) return ('now_night', 'now_dawn', k(5, 6.4), 1 - k(5, 6.4));
    if (h < 7.2) return ('now_dawn', 'now_dawn', 0, 0);
    if (h < 8.6) return ('now_dawn', 'now_day', k(7.2, 8.6), 0);
    if (h < 16.4) return ('now_day', 'now_day', 0, 0);
    if (h < 18) return ('now_day', 'now_dusk', k(16.4, 18), k(16.4, 18) * 0.7);
    if (h < 18.7) return ('now_dusk', 'now_dusk', 0, 0.7);
    if (h < 20.2) return ('now_dusk', 'now_night', k(18.7, 20.2), 0.7 + 0.3 * k(18.7, 20.2));
    return ('now_night', 'now_night', 0, 1);
  }

  @override
  State<SceneView> createState() => _SceneViewState();
}

/// 慢慢动的画面共用一个节拍，一起画一次。每块各画各的，屏幕会一直在重画，费电
class _Beat {
  static final _all = <_SceneViewState>{};
  static Timer? _timer;
  static int _n = 0;

  static void join(_SceneViewState s) {
    if (_all.add(s)) s.last = -1;
    _timer ??= Timer.periodic(const Duration(milliseconds: 33), (_) => _go());
  }

  static void leave(_SceneViewState s) {
    _all.remove(s);
    if (_all.isEmpty) {
      _timer?.cancel();
      _timer = null;
    }
  }

  static void _go() {
    final b = SchedulerBinding.instance;
    if (!b.framesEnabled) return;
    // 电脑上窗口不在最前面：再慢 4 倍
    if (b.lifecycleState == AppLifecycleState.inactive && ++_n % 4 != 0) return;
    for (final s in _all.toList()) {
      if (!s.ticker.muted) s._step();
    }
  }
}

class _SceneViewState extends State<SceneView> with SingleTickerProviderStateMixin {
  late final Ticker ticker = createTicker((_) => _step());
  final frame = ValueNotifier(0);
  double last = -1;
  ui.FragmentShader? shader;
  ui.Image? a, b, m;
  bool wide = false, asked = false;
  late double shown = widget.instant ? 1.0 : 0.0;
  String loadedFor = '';

  SceneDef get def => sceneTable[wide && sceneTable.containsKey('${widget.name}_w') ? '${widget.name}_w' : widget.name] ?? sceneTable['now']!;

  @override
  void initState() {
    super.initState();
    Tilt.listen();
    SceneView.stillness.addListener(_quiet);
    widget.control?.addListener(_poke);
  }

  @override
  void didUpdateWidget(SceneView old) {
    super.didUpdateWidget(old);
    if (old.control != widget.control) {
      old.control?.removeListener(_poke);
      widget.control?.addListener(_poke);
    }
    _load();
    _run();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void dispose() {
    SceneView.stillness.removeListener(_quiet);
    widget.control?.removeListener(_poke);
    _Beat.leave(this);
    ticker.dispose();
    shader?.dispose();
    frame.dispose();
    super.dispose();
  }

  void _poke() => frame.value++;
  void _quiet() {
    if (!mounted) return;
    if (still) shown = 1;
    _run();
    frame.value++;
  }

  bool get still => SceneView.still;

  bool get moving => widget.play && !SceneView.still && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  /// 静水要跟手、小块的雨要顺，跟着屏幕刷新；别的都是慢慢动的，30 帧就够
  bool get _fast {
    if (def.fx == 'water') return true;
    final big = MediaQuery.sizeOf(context) * MediaQuery.devicePixelRatioOf(context);
    return def.fx == 'rain' && big.width * big.height < 2.8e6;
  }

  void _run() {
    final go = moving, fast = go && _fast;
    fast ? _Beat.leave(this) : (go ? _Beat.join(this) : _Beat.leave(this));
    if (fast && !ticker.isActive) {
      last = -1;
      ticker.start();
    } else if (!fast && ticker.isActive) {
      ticker.stop();
    }
  }

  void _step() {
    final now = SceneClock.t;
    final dt = last < 0 ? 0.0 : (now - last).clamp(0.0, 0.1);
    last = now;
    Tilt.step();
    if (a != null && shown < 1) shown = math.min(1, shown + dt / 0.7);
    frame.value++;
    final n = now * 30 ~/ 1;
    if (n != Art.pulse.value) Art.pulse.value = n;
  }

  /// 画面有多宽就解多大的图，省内存
  double box = 0;
  int? _fit(SceneDef d) {
    final w = d.im.endsWith('_w');
    final need = box * MediaQuery.devicePixelRatioOf(context) * 1.06;
    for (final x in w ? const [900, 1280, 1920] : const [560, 820, 1180]) {
      if (need <= x) return x;
    }
    return null;
  }

  /// 先把一条路的图和着色器备好，等会儿接上时不断
  static Future<void> warm(String name, {required bool wide, required int? width}) async {
    final d = sceneTable[wide && sceneTable.containsKey('${name}_w') ? '${name}_w' : name];
    if (d == null) return;
    await Future.wait([Art.load('scene/${d.im}.webp', width: width), if (d.im2.endsWith('_blur')) Art.load('scene/m/${d.im2}.webp'), Art.load('scene/m/${d.map}.webp'), Art.fx(d.fx)]);
  }

  Future<void> _load() async {
    if (!mounted) return;
    final d = def;
    final small = _fit(d);
    var ia = d.im, ib = d.im2;
    if (widget.name == 'now') {
      final s = SceneView.sky(widget.hour ?? DateTime.now());
      final w = d.im.endsWith('_w') ? '_w' : '';
      ia = s.$1 + w;
      ib = s.$2 + w;
    }
    final nx = widget.next;
    if (nx != null && d.fx == 'water') ib = (sceneTable[wide && sceneTable.containsKey('${nx}_w') ? '${nx}_w' : nx] ?? d).im;
    if (nx != null) unawaited(warm(nx, wide: wide, width: small));
    final key = '${d.fx}|$ia|$ib|${d.map}|$small';
    if (key == loadedFor) return;
    loadedFor = key;
    final r = await Future.wait([
      Art.load('scene/$ia.webp', width: small),
      ib.isEmpty || ib == ia ? Future.value(null) : Art.load(ib.endsWith('_blur') ? 'scene/m/$ib.webp' : 'scene/$ib.webp', width: ib.endsWith('_blur') ? null : small),
      Art.load('scene/m/${d.map}.webp'),
    ]);
    final p = await Art.fx(d.fx);
    if (!mounted || key != loadedFor) return;
    setState(() {
      a = r[0];
      b = r[1] ?? r[0];
      m = r[2];
      shader?.dispose();
      shader = p?.fragmentShader();
      if (!moving) shown = 1;
    });
    _run();
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.ink ?? Bw.of(context).canvas;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth > box.maxHeight * 1.15;
      // 盖得住整块的那张图，要按多宽来解
      final need = math.max(box.maxWidth, box.maxHeight * (w ? 16 / 9 : 3 / 4));
      if (w != wide || !asked || (need - this.box).abs() > 60) {
        asked = true;
        this.box = need;
        wide = w;
        scheduleMicrotask(_load);
      }
      return RepaintBoundary(child: CustomPaint(size: Size.infinite, isComplex: true, willChange: moving, painter: _ScenePainter(this, ink)));
    });
  }
}

class _ScenePainter extends CustomPainter {
  final _SceneViewState s;
  final Color ink;
  _ScenePainter(this.s, this.ink) : super(repaint: s.frame);

  static const _heroFade = {SceneFit.hero: [0.42, 0.97, 1.0, 1.0], SceneFit.card: [0.30, 1.08, 1.0, 1.0], SceneFit.side: [0.60, 1.05, 1.0, 0.74]};

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = ink);
    final a = s.a, b = s.b, m = s.m, sh = s.shader;
    if (a == null) return;
    final d = s.def, v = d.v, w = s.widget;
    final fade = w.fade ?? _heroFade[w.fit] ?? v.sublist(2, 6);
    final focus = w.focus ?? Offset(v[0], v[1]);
    if (sh == null || b == null || m == null) return _plain(canvas, size, a, fade, focus);
    final c = w.control, t = SceneClock.t;
    var i = 0;
    void f(double x) => sh.setFloat(i++, x);
    void l(Iterable<double> x) => x.forEach(f);
    var mix = c?.mix ?? 0, stars = 1.0;
    if (w.name == 'now') {
      final k = SceneView.sky(w.hour ?? DateTime.now());
      mix = k.$3;
      stars = k.$4;
    }
    l([size.width, size.height, t, mix, Tilt.now.dx, Tilt.now.dy, focus.dx, focus.dy, a.width / 1, a.height / 1]);
    f(Curves.easeOut.transform(s.shown.clamp(0.0, 1.0)));
    f(c?.glow ?? 1);
    l(fade);
    l([ink.r, ink.g, ink.b]);
    f(c?.phase ?? 0.5 + 0.5 * math.sin(t * 0.21));
    l(v.sublist(6, 10));
    l([v[10], v[11], v[12], (c?.light ?? -1) >= 0 ? c!.light : v[13]]);
    l([v[14] * stars * stars, v[15], v[16], w.name == 'now' ? stars : v[17]]);
    if (d.fx == 'water') {
      for (var k = 0; k < 4; k++) {
        final r = c != null && k < c._rings.length ? c._rings[k] : null;
        final age = r == null ? -1.0 : t - r.born;
        l(r == null || age > 9 ? const [0, 0, -1, 0] : [r.at.dx, r.at.dy, age, r.power]);
      }
    } else {
      l(v.sublist(18, 26));
      l(const [0, 0, -1, 0, 0, 0, -1, 0]);
    }
    sh
      ..setImageSampler(0, a, filterQuality: FilterQuality.medium)
      ..setImageSampler(1, b, filterQuality: FilterQuality.medium)
      ..setImageSampler(2, m, filterQuality: FilterQuality.medium);
    canvas.drawRect(Offset.zero & size, Paint()..shader = sh);
  }

  /// 着色器用不了：静止的图加一层往下的渐变
  void _plain(Canvas canvas, Size size, ui.Image a, List<double> fade, Offset focus) {
    final iw = a.width.toDouble(), ih = a.height.toDouble();
    final k = math.max(size.width / iw, size.height / ih);
    final sw = size.width / k, shh = size.height / k;
    final x = (focus.dx * iw - sw / 2).clamp(0.0, iw - sw), y = (focus.dy * ih - shh / 2).clamp(0.0, ih - shh);
    canvas.drawImageRect(a, Rect.fromLTWH(x, y, sw, shh), Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, size.height * fade[0]), Offset(0, size.height * fade[1]), [ink.withValues(alpha: 0), ink.withValues(alpha: fade[2])]));
  }

  @override
  bool shouldRepaint(_ScenePainter old) => true;
}
