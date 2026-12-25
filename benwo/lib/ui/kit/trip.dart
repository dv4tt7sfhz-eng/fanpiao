// 一镜到底：六个地方连成一个镜头。镜头的位置是一个数 s（0 到 6 绕一圈），手指、按钮、刻度都只是在改 s。
// 每个地方是真的立体模型（前景 + 后面补出来的景），着色器和表由 tool/trip/ 生成。
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'scene.dart';
import 'tokens.dart';
import 'trip_table.dart';

const tripPlaces = ['now', 'tired', 'bored', 'avoid', 'focus', 'mine'];
const _n = 6;
int _mod(int i) => ((i % _n) + _n) % _n;

double _smooth(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// 图和着色器：用到哪段才备哪段
class TripArt {
  static final _img = <String, ui.Image>{};
  static final _img0 = <String, Future<void>>{};
  static final _fx = <String, ui.FragmentShader>{};
  static final _fx0 = <String, Future<void>>{};
  static final _bad = <String>{};
  static final loaded = ValueNotifier(0);

  /// 打包机器上查快慢用
  static void Function(String)? note;

  static ui.Image? image(String n) => _img[n];
  static ui.FragmentShader? shader(String n) => _fx[n];

  /// 这台设备上用不了的那段，不用等它
  static bool bad(String n) => _bad.contains(n);

  static Future<void> load(String n, {int? width}) => _img0[n] ??= () async {
        try {
          final b = await rootBundle.load(n.contains('/') ? 'assets/$n.webp' : 'assets/trip/$n.webp');
          final c = await ui.instantiateImageCodec(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes), targetWidth: width);
          _img[n] = (await c.getNextFrame()).image;
          c.dispose();
          loaded.value++;
        } catch (e) {
          debugPrint('画面 $n 读不出来：$e');
          _img0.remove(n);
        }
      }();

  /// 着色器。编译完才算有：Windows 和安卓在后台线程编译，提前拿去画会把整个画面卡住
  static Future<void> fx(String n) => _fx0[n] ??= () async {
        try {
          final t = Stopwatch()..start(), sh = (await ui.FragmentProgram.fromAsset('shaders/$n.frag')).fragmentShader();
          if (Platform.isWindows || Platform.isAndroid) await compiled();
          note?.call('编译 $n：${t.elapsedMilliseconds} 毫秒');
          _fx[n] = sh;
          loaded.value++;
        } catch (e) {
          debugPrint('镜头 $n 用不了：$e');
          _bad.add(n);
        }
      }();

  /// 等后台编译做完：先让画图线程把活交出去，再在后台线程后面排 1×1 的小图，它好了，前面的也好了。
  /// 后台一次只编一个、不按先后；刚打开时系统自己的几十个也在排，所以多排几张
  static int _line = 100;
  static Future<void> compiled() async {
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 1, 1), Paint());
    final pic = rec.endRecording(), n = _line;
    _line = 10;
    try {
      (await pic.toImage(1, 1)).dispose();
      for (var i = 0; i < n; i++) {
        final c = await ui.instantiateImageCodec(_dot);
        (await c.getNextFrame()).image.dispose();
        c.dispose();
      }
    } finally {
      pic.dispose();
    }
  }

  static final _dot = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
}

/// 走近以后停在哪：读和写是把镜头推到纸占满
class TripWhere {
  final int a, b;
  final double p;
  const TripWhere(this.a, this.b, this.p);

  /// 抬头、低头那两段：字跟着往下沉，不是往前飞
  bool get sky => (a == 4 && b == 5) || (a == 5 && b == 4) || (a == 5 && b == 0) || (a == 0 && b == 5);
}

class _Ride {
  final double from, to, seconds;
  final VoidCallback? done;
  VoidCallback? near;
  double t = 0;
  _Ride(this.from, this.to, this.seconds, this.done, [this.near]);
}

class _Jump {
  final int a, b;
  final double seconds;
  double t = 0, p = 0;
  final VoidCallback? done;
  VoidCallback? near;
  _Jump(this.a, this.b, this.seconds, this.done, [this.near]);
}

/// 镜头。改它的数，画面和字一起动
class TripCamera extends ChangeNotifier {
  double s, _v = 0, close = 0, closeTo = 0;
  double? _aim;
  _Ride? _ride;
  _Jump? _jump;
  double? _drag;
  int _home = 0;

  /// 左右拖：绕着看
  Offset pan = Offset.zero, _panTo = Offset.zero;

  /// 正在做事（听雨、读、写、专注）：手指不带镜头
  bool busy = false;
  void Function(int place)? onArrive;

  /// 开头：光球从湖上飞进小屋的窗，走了多少。1 是已经在窗里（没有开头也是 1）
  double intro;
  static const lampSeconds = 2.8;

  /// 前面这一截是吸气，光球胀大；后面呼气，它飞走
  static const inhale = 0.35;
  TripCamera([int at = 0, bool lamp = false])
      : s = at * 1.0,
        intro = lamp && !SceneView.still ? 0 : 1;

  int get place => _jump != null ? (_jump!.p < 0.5 ? _jump!.a : _jump!.b) : _mod(s.round());
  bool get travelling => intro < 1 || _jump != null || _ride != null || _aim != null || _drag != null;
  bool get moving => travelling || (closeTo - close).abs() > 0.002 || pan.distance > 0.004;
  TripWhere get where {
    final j = _jump;
    if (j != null) return TripWhere(j.a, j.b, j.p);
    final i = (s + 1e-6).floor(), f = s - i;
    return TripWhere(_mod(i), _mod(i + 1), f < 1e-4 ? 0 : f);
  }

  /// 接下来要走哪一段
  (int, int)? get ahead {
    final j = _jump;
    if (j != null) return (j.a, j.b);
    final to = _ride?.to ?? _aim;
    if (to == null || (to - s).abs() < 1e-6) return null;
    final i = to > s ? (s + 1e-6).floor() : (s - 1e-6).ceil() - 1;
    return (_mod(i), _mod(i + 1));
  }

  /// 直接站到一个地方（截图、第一次打开）
  void put(double at, {double close = 0}) {
    s = at;
    intro = 1;
    _v = 0;
    _aim = null;
    _ride = null;
    _jump = null;
    _drag = null;
    this.close = closeTo = close;
    notifyListeners();
  }

  /// 飞到一个地方。隔壁的走过去，隔得远的有直接的一段。near：还差 0.4 秒就到
  void goTo(int i, {double seconds = 2.7, VoidCallback? done, VoidCallback? near}) {
    if (busy || _jump != null) return;
    final here = _mod(s.round()), d = _mod(i - here);
    if (d == 0 && s == s.roundToDouble()) {
      near?.call();
      done?.call();
      return;
    }
    _v = 0;
    _aim = null;
    if (SceneView.still) {
      put(i * 1.0);
      onArrive?.call(i);
      near?.call();
      done?.call();
      return;
    }
    if (d <= 1 || d == _n - 1) {
      _ride = _Ride(s, s.roundToDouble() + (d == 0 ? 0 : (d == 1 ? 1 : -1)), seconds, done, near);
    } else {
      _ride = null;
      _jump = _Jump(here, i, seconds * 1.1, done, near);
    }
    notifyListeners();
  }

  /// 按一段时间走到 to（可以停在两个地方中间：书页占满、纸占满）
  void ride(double to, {double seconds = 2.3, VoidCallback? done}) {
    _aim = null;
    _v = 0;
    if (SceneView.still) {
      put(to, close: closeTo);
      done?.call();
      return;
    }
    _ride = _Ride(s, to, seconds, done);
    notifyListeners();
  }

  void nearer(bool on) {
    closeTo = on ? 1 : 0;
    if (SceneView.still) close = closeTo;
    notifyListeners();
  }

  // 手指
  double _s0 = 0;
  void grab() {
    if (busy || _jump != null) return;
    _ride = null;
    _aim = null;
    _home = s.round();
    _s0 = s;
    _drag = s;
    notifyListeners();
  }

  /// up：往上滑了几屏。side：往旁边滑了几屏
  void pull(double up, double side) {
    if (_drag == null) return;
    _drag = (_s0 + up / 0.82).clamp(_home - 1.0, _home + 1.0);
    _panTo = Offset((-side * 2.4).clamp(-1.0, 1.0), 0);
  }

  void release({bool turn = true}) {
    if (_drag == null) return;
    _drag = null;
    final o = s - _home;
    double t = _home * 1.0;
    if (turn) t = _v.abs() > 0.35 ? (_v > 0 ? s.ceilToDouble() : s.floorToDouble()) : (o.abs() > 0.16 ? _home + o.sign : _home * 1.0);
    _aim = t;
    _v = _v.clamp(-1.6, 1.6);
    notifyListeners();
  }

  /// 走一步。返回这一步有没有动
  bool step(double dt) {
    final was = moving;
    if (intro < 1) {
      intro = math.min(1, intro + math.min(dt, 0.05) / lampSeconds);
      if (intro < 1) return true;
    }
    final j = _jump, r = _ride, d = _drag, m = _aim;
    if (j != null) {
      j.t += dt;
      j.p = _smooth(0, 1, j.t / j.seconds);
      if (j.t >= j.seconds - 0.4) _near(j.near, () => j.near = null);
      if (j.t >= j.seconds) {
        s = j.b * 1.0;
        _jump = null;
        _arrived();
        j.done?.call();
      }
    } else if (r != null) {
      r.t += dt;
      s = r.from + (r.to - r.from) * _smooth(0, 1, r.t / r.seconds);
      if (r.t >= r.seconds - 0.4) _near(r.near, () => r.near = null);
      if (r.t >= r.seconds) {
        s = r.to;
        _ride = null;
        _arrived();
        r.done?.call();
      }
    } else if (d != null) {
      final o = s;
      s += (d - s) * (1 - math.exp(-dt * 15));
      _v = _v * 0.7 + (s - o) / math.max(dt, 0.004) * 0.3;
    } else if (m != null) {
      const w = 3.4;
      _v += (-w * w * (s - m) - 2 * w * _v) * dt;
      s += _v * dt;
      if ((s - m).abs() < 4e-4 && _v.abs() < 4e-3) {
        s = m;
        _v = 0;
        _aim = null;
        _arrived();
      }
    }
    close += (closeTo - close) * (1 - math.exp(-dt * 1.9));
    if ((closeTo - close).abs() < 5e-4) close = closeTo;
    if (d == null) _panTo *= math.exp(-dt * 0.55);
    if (_panTo.distance < 0.002) _panTo = Offset.zero;
    pan += (_panTo - pan) * (1 - math.exp(-dt * 3.2));
    return was || moving;
  }

  void _near(VoidCallback? f, VoidCallback clear) {
    if (f == null) return;
    clear();
    f();
  }

  void _arrived() {
    if (s == s.roundToDouble()) {
      s = _mod(s.round()) * 1.0;
      onArrive?.call(s.round());
    }
  }

  void poke() => notifyListeners();
}

/// 整屏的镜头，上面放字和按钮。字用 [Fly] 包一下，就在同一个空间里跟着飞
class TripStage extends StatefulWidget {
  final TripCamera camera;
  final Widget child;

  /// 被别的页完全盖住时停下
  final bool play;
  const TripStage({super.key, required this.camera, required this.child, this.play = true});
  @override
  State<TripStage> createState() => _TripStageState();
}

class _TripStageState extends State<TripStage> with SingleTickerProviderStateMixin {
  late final Ticker ticker = createTicker((_) => _tick());
  final frame = ValueNotifier(0);
  Timer? beat;
  double last = -1, born = -1, live = -1;
  bool photo = false;
  bool wide = false;
  int? cut;
  String times = '';

  // 清晰度：一帧画多少个点。显卡跟不上就少画一点再放大。动的时候和停着的时候分开算，换一页也记得
  static final _dots = [2.1e6, 4.0e6];
  static const _limit = [15.5, 14.0];
  final _drawn = <int, (int, double)>{};
  final _cost = [<double>[], <double>[]];
  double scaleOf(double dots) => math.min(1, math.sqrt(_dots[cam.moving ? 0 : 1] / dots));
  void drew(double dots) {
    if (_drawn.length > 200) _drawn.clear();
    _drawn[ui.PlatformDispatcher.instance.frameData.frameNumber] = (cam.moving ? 0 : 1, dots);
  }

  TripCamera get cam => widget.camera;

  @override
  void initState() {
    super.initState();
    Tilt.listen();
    cam.addListener(_wake);
    SceneView.stillness.addListener(_wake);
    TripArt.loaded.addListener(_poke);
    SchedulerBinding.instance.addTimingsCallback(_timing);
  }

  @override
  void didUpdateWidget(TripStage old) {
    super.didUpdateWidget(old);
    if (old.camera != cam) {
      old.camera.removeListener(_wake);
      cam.addListener(_wake);
    }
    _wake();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wake();
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_timing);
    cam.removeListener(_wake);
    SceneView.stillness.removeListener(_wake);
    TripArt.loaded.removeListener(_poke);
    beat?.cancel();
    ticker.dispose();
    frame.dispose();
    super.dispose();
  }

  void _poke() {
    if (mounted) frame.value++;
  }

  bool get still => SceneView.still || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  /// 动的时候跟着屏幕刷新；停在一个地方时慢慢动，30 帧就够
  void _wake() {
    if (!mounted) return;
    frame.value++;
    final on = widget.play && !still && TickerMode.valuesOf(context).enabled;
    if (on && cam.moving) {
      beat?.cancel();
      beat = null;
      if (!ticker.isActive) {
        last = -1;
        ticker.start();
      }
    } else {
      if (ticker.isActive) ticker.stop();
      if (on) {
        beat ??= Timer.periodic(const Duration(milliseconds: 33), (_) => _slowTick());
      } else {
        beat?.cancel();
        beat = null;
      }
    }
  }

  int _k = 0;
  void _slowTick() {
    final b = SchedulerBinding.instance;
    if (!b.framesEnabled || !mounted) return;
    if (b.lifecycleState == AppLifecycleState.inactive && ++_k % 4 != 0) return;
    _tick();
  }

  void _tick() {
    final now = SceneClock.t, gap = last < 0 ? 0.0 : now - last, dt = math.min(gap, _most);
    // 偶尔卡一下：镜头不跳过去。一直这么慢：按真的时间走，不能走成慢动作
    _most = gap > 0.05 ? math.min(_most * 1.6, 0.5) : 0.05;
    last = now;
    Tilt.step();
    // 那一段还在准备：镜头在原地等一下再出发，不半路卡住
    final q = cam.ahead;
    if (q == null || _ready(q.$1, q.$2)) {
      _held = -1;
    } else if (_held < 0) {
      _held = now;
      unawaited(_hurry(q.$1, q.$2));
    }
    if (cam.intro < 1) {
      _since ??= now;
      final w = wide ? '_w' : '', gone = still || TripArt.bad('lamp_in$w') || now - _since! > 8;
      // 小屋备好了、也看清光球了，它才动身
      final ok = _lakeReady && TripArt.shader('place_now$w') != null && TripArt.image(file('now')) != null && TripArt.image('${file('now')}_aux') != null && born >= 0 && now - born > 0.5;
      if (gone) cam.intro = 1;
      cam.step(ok ? dt : 0);
    } else {
      cam.step(_held >= 0 && now - _held < 2.5 ? 0 : dt);
    }
    frame.value++;
    final n = now * 30 ~/ 1;
    if (n != Art.pulse.value) Art.pulse.value = n;
    if (cam.moving != ticker.isActive) _wake();
  }

  double _held = -1, _most = 0.05;
  double? _since;
  static const _lake = ['lamp/near', 'lamp/far', 'lamp/wide'];
  bool get _lakeReady => TripArt.shader('lamp_in${wide ? '_w' : ''}') != null && _lake.every((n) => TripArt.image(n) != null);

  /// 开头那一层：湖和光球
  ui.FragmentShader? lamp(double w, double h, double expo) {
    if (!_lakeReady) return null;
    final sh = TripArt.shader('lamp_in${wide ? '_w' : ''}')!, tilt = Tilt.now * 0.8 + cam.pan;
    final v = [w, h, tilt.dx.clamp(-1.0, 1.0), tilt.dy.clamp(-1.0, 1.0), SceneClock.t, cam.intro, 0.0, 1.0, expo];
    for (var i = 0; i < v.length; i++) {
      sh.setFloat(i, v[i]);
    }
    for (var i = 0; i < 3; i++) {
      sh.setImageSampler(i, TripArt.image(_lake[i])!, filterQuality: FilterQuality.low);
    }
    return sh;
  }
  static String _shot(int a, int b) {
    final x = '${tripPlaces[a]}_${tripPlaces[b]}';
    return tripShots.contains(x) ? x : '${tripPlaces[b]}_${tripPlaces[a]}';
  }

  bool _ready(int a, int b) {
    final n = 'trip_${_shot(a, b)}${wide ? '_w' : ''}';
    return TripArt.bad(n) || (TripArt.shader(n) != null && TripArt.image(file(tripPlaces[a])) != null && TripArt.image(file(tripPlaces[b])) != null);
  }

  Future<void> _hurry(int a, int b) async {
    for (final i in [a, b]) {
      final n = file(tripPlaces[i]);
      unawaited(TripArt.load(n, width: cut));
      unawaited(TripArt.load('${n}_aux'));
    }
    if (tripClouds.contains(_shot(a, b))) unawaited(TripArt.load('cloud'));
    await TripArt.fx('trip_${_shot(a, b)}${wide ? '_w' : ''}');
  }

  void _timing(List<ui.FrameTiming> l) {
    if (TripArt.note != null) {
      for (final t in l) {
        if (t.rasterDuration.inMilliseconds > 90) TripArt.note!('卡了一帧 ${t.rasterDuration.inMilliseconds} 毫秒');
      }
    }
    for (final t in l) {
      final d = _drawn.remove(t.frameNumber);
      if (d == null || d.$2 > _dots[d.$1] * 1.1) continue;
      final k = d.$1, c = _cost[k]..add(t.rasterDuration.inMicroseconds / 1000);
      if (c.length < 16 && !(c.length >= 5 && c.reduce((a, b) => a + b) > 500)) continue;
      // 取中间的那个数：偶尔卡一下不算
      c.sort();
      final m = c[c.length ~/ 2], was = _dots[k];
      c.clear();
      if (m > _limit[k]) {
        _dots[k] = math.max(2.4e5, d.$2 * (_limit[k] * 0.8 / m).clamp(0.3, 0.85));
      } else if (m < _limit[k] * 0.4 && was < 4e6) {
        _dots[k] = was * 1.2;
      }
      if (_dots[k] != was) {
        TripArt.note?.call('${k == 0 ? '动' : '停'}着画一帧 ${m.toStringAsFixed(1)} 毫秒，${(d.$2 / 1e6).toStringAsFixed(2)} → ${(_dots[k] / 1e6).toStringAsFixed(2)} 百万点');
        _cost[k].clear();
      }
    }
  }

  /// 「现在」按钟点换：清晨、白天、傍晚、晚上
  static String sky(DateTime d) {
    final h = d.hour + d.minute / 60;
    if (h < 5.6 || h >= 19.4) return 'now';
    if (h < 8) return 'now_dawn';
    if (h < 17) return 'now_day';
    return 'now_dusk';
  }

  String file(String place) {
    final n = place == 'now' ? (times.isEmpty ? 'now' : times) : place;
    return wide ? '${n}_w' : n;
  }

  /// 把数和图喂给着色器。图没齐返回 false
  bool feed(ui.FragmentShader sh, String a, String? b, double w, double h, {double p = 0, double close = 0, double expo = 1, bool cloud = false}) {
    final names = [file(a), '${file(a)}_aux', if (b != null) ...[file(b), '${file(b)}_aux'], if (cloud) 'cloud'];
    final im = [for (final n in names) TripArt.image(n)];
    if (im.contains(null)) return false;
    final tilt = Tilt.now * 0.8 + cam.pan;
    final v = [w, h, tilt.dx.clamp(-1.0, 1.0), tilt.dy.clamp(-1.0, 1.0), SceneClock.t, p, close, 1.0, expo];
    for (var i = 0; i < v.length; i++) {
      sh.setFloat(i, v[i]);
    }
    for (var i = 0; i < im.length; i++) {
      sh.setImageSampler(i, im[i]!, filterQuality: FilterQuality.low);
    }
    return true;
  }

  /// 先在一小块看不见的地方画一次：显卡第一次用会卡一下，别卡在镜头动的时候
  static final _warm = <String>{};
  Future<void> warm(String name, String a, [String? b]) async {
    final sh = TripArt.shader(name);
    if (still || sh == null || !mounted || !_warm.add(name)) return;
    if (!feed(sh, a, b, 16, 16, p: b == null ? 0 : 0.5, cloud: b != null && tripClouds.contains('${a}_$b'))) {
      _warm.remove(name);
      return;
    }
    final t = Stopwatch()..start(), rec = ui.PictureRecorder();
    Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 16, 16), Paint()..shader = sh);
    final pic = rec.endRecording();
    try {
      (await pic.toImage(16, 16)).dispose();
    } catch (_) {}
    pic.dispose();
    TripArt.note?.call('第一次画 $name：${t.elapsedMilliseconds} 毫秒');
  }

  bool _busyLoading = false;
  String _loadedFor = '';

  /// 镜头在动时先等等
  Future<void> _rest() async {
    while (cam.travelling && mounted) {
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
  }

  /// 先备眼前的，再备从这儿一步能走到的，最后备远的。一段一段来，手在动的时候等一等
  Future<void> _load() async {
    final key = '$wide$times';
    if (_busyLoading || key == _loadedFor || !mounted) return;
    _busyLoading = true;
    _loadedFor = key;
    final w = wide ? '_w' : '', here = cam.place, k = cut;
    Future<void> place(int i) async {
      final at = tripPlaces[_mod(i)], n = file(at);
      await Future.wait([TripArt.load(n, width: k), TripArt.load('${n}_aux')]);
      if (i != here) await _rest();
      await TripArt.fx('place_$at$w');
      if (i != here) await _rest();
      await warm('place_$at$w', at);
    }

    Future<void> shot(int a, int b) async {
      final x = _shot(_mod(a), _mod(b)), q = x.split('_');
      if (!mounted) return;
      if (tripClouds.contains(x)) await TripArt.load('cloud');
      await _rest();
      await TripArt.fx('trip_$x$w');
      await _rest();
      await warm('trip_$x$w', q[0], q[1]);
    }

    if (cam.intro < 1) {
      await Future.wait([for (final n in _lake) TripArt.load(n), TripArt.fx('lamp_in$w')]);
      _poke();
    }
    await place(here);
    _poke();
    for (final d in const [1, 2, 3, -1, -2]) {
      if (!mounted) break;
      await place(here + d);
      await shot(here, here + d);
    }
    for (final x in tripShots) {
      if (!mounted) break;
      final q = x.split('_');
      await shot(tripPlaces.indexOf(q[0]), tripPlaces.indexOf(q[1]));
    }
    _busyLoading = false;
    if (mounted) unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth > box.maxHeight * 1.1;
      final t = SceneClock.fixed == null ? sky(DateTime.now()) : '';
      if (w != wide || times != t || cut == null) {
        wide = w;
        times = t;
        final need = math.max(box.maxWidth, box.maxHeight * (w ? 16 / 9 : 3 / 4)) * MediaQuery.devicePixelRatioOf(context) * 1.1;
        cut = (w ? const [1280, 1920, 2560] : const [820, 1180, 1536]).firstWhere((x) => need <= x, orElse: () => w ? 2560 : 1536);
        scheduleMicrotask(_load);
      }
      return _TripScope(
        state: this,
        child: _Space(
          camera: cam,
          frame: frame,
          child: Stack(fit: StackFit.expand, children: [
            RepaintBoundary(child: CustomPaint(size: Size.infinite, isComplex: true, willChange: true, painter: _TripPainter(this, Bw.of(context).canvas, MediaQuery.devicePixelRatioOf(context)))),
            widget.child,
          ]),
        ),
      );
    });
  }
}

class _TripScope extends InheritedWidget {
  final _TripStageState state;
  const _TripScope({required this.state, required super.child});
  @override
  bool updateShouldNotify(_TripScope old) => old.state != state;
}

class _TripPainter extends CustomPainter {
  final _TripStageState s;
  final Color ink;
  final double dpr;
  _TripPainter(this.s, this.ink, this.dpr) : super(repaint: s.frame);

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(all, Paint()..color = ink);
    if (size.isEmpty) return;
    final q = s.cam.where, a = tripPlaces[q.a], b = tripPlaces[q.b], suf = s.wide ? '_w' : '';
    // 画小一点再放大：显卡慢的时候用
    final dots = size.width * size.height * dpr * dpr, k = SceneView.still ? 1.0 : s.scaleOf(dots), small = k < 0.98;
    s.drew(dots * (small ? k * k : 1));
    final w = small ? (size.width * dpr * k).floorToDouble() : size.width, h = small ? (size.height * dpr * k).floorToDouble() : size.height;
    if (s.cam.intro < 1) return _lampIn(canvas, all, w, h, small);
    if (s.born < 0 && TripArt.image(s.file(a)) != null) s.born = SceneClock.t;
    final intro = SceneView.still || s.born < 0 ? 1.0 : _smooth(0, 1.4, SceneClock.t - s.born);
    ui.FragmentShader? sh;
    var ok = false;
    if (q.p > 0) {
      final x = '${a}_$b', rev = !tripShots.contains(x), n = rev ? '${b}_$a' : x;
      sh = TripArt.shader('trip_$n$suf');
      ok = sh != null && s.feed(sh, rev ? b : a, rev ? a : b, w, h, p: rev ? 1 - q.p : q.p, expo: intro, cloud: tripClouds.contains(n));
    }
    if (!ok) {
      // 那一段还没备好：先暗下去，再从下一个地方亮起来
      final at = q.p < 0.5 ? a : b;
      sh = TripArt.shader('place_$at$suf');
      ok = sh != null && s.feed(sh, at, null, w, h, close: q.p > 0 ? 0 : s.cam.close, expo: intro * (q.p > 0 ? math.pow((2 * q.p - 1).abs(), 1.4).toDouble() : 1));
      if (!ok) return _plain(canvas, size, at, intro);
    }
    if (s.live < 0) s.live = SceneClock.t;
    if (!small) {
      canvas.drawRect(all, Paint()..shader = sh);
      return _melt(canvas, size, a, q.p);
    }
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..shader = sh);
    final pic = rec.endRecording(), im = pic.toImageSync(w.toInt(), h.toInt());
    canvas.drawImageRect(im, Rect.fromLTWH(0, 0, w, h), all, Paint()..filterQuality = FilterQuality.low);
    pic.dispose();
    im.dispose();
    _melt(canvas, size, a, q.p);
  }

  /// 开头：下面是小屋，上面盖着湖和光球
  void _lampIn(Canvas canvas, Rect all, double w, double h, bool small) {
    if (s.lamp(w, h, 1) == null) return;
    if (s.born < 0) s.born = SceneClock.t;
    final lit = _smooth(0, 0.9, SceneClock.t - s.born), rec = small ? ui.PictureRecorder() : null, c = rec == null ? canvas : Canvas(rec), r = Rect.fromLTWH(0, 0, w, h);
    c.drawRect(r, Paint()..color = const Color(0xFF000000));
    // 小屋还全被盖住的时候不用画
    final sh = TripArt.shader('place_now${s.wide ? '_w' : ''}');
    if (s.cam.intro > 0.44 && sh != null && s.feed(sh, 'now', null, w, h)) c.drawRect(r, Paint()..shader = sh);
    c.drawRect(r, Paint()..shader = s.lamp(w, h, lit));
    s.live = SceneClock.t - 1;
    if (rec == null) return;
    final pic = rec.endRecording(), im = pic.toImageSync(w.toInt(), h.toInt());
    canvas.drawImageRect(im, r, all, Paint()..filterQuality = FilterQuality.low);
    pic.dispose();
    im.dispose();
  }

  /// 照片化开，变成能走进去的
  void _melt(Canvas canvas, Size size, String at, double p) {
    final k = SceneView.still || !s.photo ? 1.0 : (SceneClock.t - s.live) / 0.7;
    if (k < 1 && p == 0) _plain(canvas, size, at, 1, 1 - _smooth(0, 1, k));
  }

  /// 着色器还没好（或者用不了）：静止的照片，取景跟镜头一样，下面慢慢暗下去
  void _plain(Canvas canvas, Size size, String at, double light, [double alpha = 1]) {
    final a = TripArt.image(s.file(at));
    if (a == null) return;
    if (alpha == 1) s.photo = true;
    final f = tripAim[s.wide ? '${at}_w' : at]!, iw = a.width * 1.0, ih = a.height * 1.0, sa = size.width / size.height, ia = iw / ih;
    final fw = (sa > ia ? 1.0 : sa / ia) / 1.12, fh = (sa > ia ? ia / sa : 1.0) / 1.12;
    final cx = f.$1.clamp(fw / 2, 1 - fw / 2), cy = f.$2.clamp(fh / 2, 1 - fh / 2);
    final all = Offset.zero & size, v = (light * 255).round();
    canvas.drawImageRect(
        a,
        Rect.fromCenter(center: Offset(cx * iw, cy * ih), width: fw * iw, height: fh * ih),
        all,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(255, 255, 255, alpha)
          ..colorFilter = v < 255 ? ColorFilter.mode(Color.fromARGB(255, v, v, v), BlendMode.modulate) : null);
    canvas.drawRect(all, Paint()..shader = ui.Gradient.linear(Offset(0, size.height * f.$3), Offset(0, size.height * f.$4), [ink.withValues(alpha: 0), ink.withValues(alpha: alpha)]));
  }

  @override
  bool shouldRepaint(_TripPainter old) => true;
}

// ---------------- 字和按钮：在镜头的空间里飞 ----------------

/// 记住舞台有多大，消失点在哪
class _Space extends SingleChildRenderObjectWidget {
  final TripCamera camera;
  final ValueNotifier<int> frame;
  const _Space({required this.camera, required this.frame, required super.child});
  @override
  _RenderSpace createRenderObject(BuildContext context) => _RenderSpace(camera, frame);
  @override
  void updateRenderObject(BuildContext context, _RenderSpace renderObject) => renderObject
    ..camera = camera
    ..frame = frame;
}

class _RenderSpace extends RenderProxyBox {
  TripCamera camera;
  ValueNotifier<int> frame;
  _RenderSpace(this.camera, this.frame);
}

/// 属于哪个地方、离镜头多近（越大越近，飞得越快）
class Fly extends SingleChildRenderObjectWidget {
  final int at;
  final double depth;
  const Fly({super.key, required this.at, this.depth = 1, required super.child});
  @override
  RenderFly createRenderObject(BuildContext context) => RenderFly(at, depth);
  @override
  void updateRenderObject(BuildContext context, RenderFly renderObject) => renderObject
    ..at = at
    ..depth = depth;
}

class RenderFly extends RenderProxyBox {
  int _at;
  double _depth;
  RenderFly(this._at, this._depth);
  set at(int v) {
    if (_at != v) markNeedsPaint();
    _at = v;
  }

  set depth(double v) {
    if (_depth != v) markNeedsPaint();
    _depth = v;
  }

  _RenderSpace? _space;
  ValueNotifier<int>? _frame;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    RenderObject? p = parent;
    while (p != null && p is! _RenderSpace) {
      p = p.parent;
    }
    _space = p as _RenderSpace?;
    _frame = _space?.frame?..addListener(_moved);
  }

  @override
  void detach() {
    _frame?.removeListener(_moved);
    _frame = null;
    _space = null;
    super.detach();
  }

  double _seen = -2;
  void _moved() {
    final r = _r;
    // 看不见的不用重画
    if (r < 0 && _seen < 0) return;
    if (r != _seen || r >= 0) markNeedsPaint();
    if ((r > 0.05 || r < 0) != (_seen > 0.05 || _seen < 0)) markNeedsSemanticsUpdate();
    _seen = r;
  }

  bool _front = false;

  /// 离开了多少：0 站在这，1 飞没了，-1 不在这
  double get _r {
    final cam = _space?.camera;
    if (cam == null) return 0;
    final q = cam.where;
    double r;
    if (_at == q.a) {
      r = q.p == 0 ? 0 : q.p / 0.36;
      _front = true;
    } else if (_at == q.b && q.p > 0) {
      r = (1 - q.p) / 0.38;
      _front = false;
    } else {
      return -1;
    }
    // 开始做事：字从身边过去，留下安静的画面
    final k = (cam.close * 1.6).clamp(0.0, 1.0);
    if (k > r) {
      r = k;
      _front = true;
    }
    return r >= 1 ? -1 : r;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final r = _r, sp = _space;
    if (r < 0) return;
    if (sp == null || child == null) return super.paint(context, offset);
    final cam = sp.camera, t = Tilt.now * 0.8 + cam.pan;
    final at = MatrixUtils.transformPoint(getTransformTo(sp), Offset.zero);
    var move = Offset(-t.dx * 9 * _depth, -t.dy * 6 * _depth);
    var k = 1.0;
    if (cam.where.sky && cam.close < 0.01) {
      move += Offset(0, r * r * sp.size.height * 0.55 * (2.15 - _depth));
    } else {
      final z = _front ? math.min(820.0, r * r * 760 * _depth) : -math.pow(r, 1.3) * 1500 * _depth;
      k = 900 / (900 - z);
    }
    final v = Offset(sp.size.width * 0.5, sp.size.height * 0.46) - at;
    final m = Matrix4.translationValues(v.dx + move.dx, v.dy + move.dy, 0)
      ..scaleByDouble(k, k, 1, 1)
      ..translateByDouble(-v.dx, -v.dy, 0, 1);
    final fade = 1 - _smooth(_front ? 0.25 : 0.10, _front ? 0.95 : 0.80, r);
    if (fade <= 0.004) return;
    void body(PaintingContext c, Offset o) => c.pushTransform(needsCompositing, o, m, super.paint);
    fade >= 0.999 ? body(context, offset) : context.pushOpacity(offset, (fade * 255).round(), body);
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final r = _r;
    return r >= 0 && r <= 0.05 && super.hitTest(result, position: position);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    final r = _r;
    if (r >= 0 && r <= 0.05) super.visitChildrenForSemantics(visitor);
  }
}

/// 省得别处再引 dart:io
bool get tripPhone => Platform.isAndroid || Platform.isIOS;

/// 盖在镜头上的页面：不画自己的画面，后面还是那个地方，镜头走近一点
class TripBehind extends InheritedWidget {
  const TripBehind({super.key, required super.child});
  static bool of(BuildContext c) => c.getElementForInheritedWidgetOfExactType<TripBehind>() != null;
  @override
  bool updateShouldNotify(TripBehind old) => false;
}

/// 从远处过来的一页，停在镜头前面
Route<T> tripRoute<T>(Widget page) => PageRouteBuilder<T>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 760),
      reverseTransitionDuration: const Duration(milliseconds: 460),
      pageBuilder: (_, _, _) => TripBehind(child: page),
      transitionsBuilder: (_, a, b, child) => DepthTransition(from: a, over: b, child: child),
    );

/// 页面切换也是镜头往前走：新的一页从远处过来，旧的一页从身边过去
class DepthTransition extends StatelessWidget {
  final Animation<double> from, over;
  final Widget child;
  const DepthTransition({super.key, required this.from, required this.over, required this.child});
  static final _in = Tween(begin: 0.90, end: 1.0).chain(CurveTween(curve: const Cubic(0.16, 0.84, 0.24, 1)));
  static final _out = Tween(begin: 1.0, end: 1.14).chain(CurveTween(curve: const Cubic(0.4, 0, 0.6, 1)));
  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: ReverseAnimation(over).drive(CurveTween(curve: const Interval(0.35, 1))),
        child: ScaleTransition(
          scale: over.drive(_out),
          child: FadeTransition(opacity: from.drive(CurveTween(curve: const Interval(0.18, 0.80, curve: Curves.easeOut))), child: ScaleTransition(scale: from.drive(_in), child: child)),
        ),
      );
}
