// 灯球：整个软件只有这一颗，垫在所有页面后面。换页面就是镜头在走，灯跟着移动、变大变小。
// 首页时它在四块钛板中间，别的时候浮在夜里的湖上。画面都是照片，在显卡里叠（shaders/lamp.frag）。
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'metal.dart';
import 'scene.dart';
import 'tokens.dart';
import 'trip.dart' show TripArt;

/// 灯球现在在干嘛。off：别的画面把它盖住了，停下
enum Spot { home, listen, think, answer, page, run, off }

/// 照片和着色器，只读一次
class LampArt {
  static ui.FragmentShader? shader;
  static final img = <ui.Image>[]; // 灯、板面的光、边、湖、宽的湖、颗粒
  static ui.Image? photo; // 着色器用不了时才读的静止照片
  static Future<void>? _all;
  static final ready = ValueNotifier(false);

  static Future<ui.Image> _read(String n) async {
    final b = await rootBundle.load('assets/lamp/$n');
    final c = await ui.instantiateImageCodec(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
    final i = (await c.getNextFrame()).image;
    c.dispose();
    return i;
  }

  /// 几张灰的照片分别放进红、绿、蓝：一次就能取到。自己一个点一个点拼：用画布叠，Windows 上只剩最后一张
  static Future<ui.Image> _pack(List<String> names) async {
    final l = await Future.wait(names.map(_read)), w = l.first.width, h = l.first.height;
    final b = [for (final i in l) (await i.toByteData())!.buffer.asUint8List()];
    for (final i in l) {
      i.dispose();
    }
    final d = await Isolate.run(() => mix(b, w * h)), c = Completer<ui.Image>();
    ui.decodeImageFromPixels(d, w, h, ui.PixelFormat.rgba8888, c.complete);
    return c.future;
  }

  static Uint8List mix(List<Uint8List> b, int n) {
    final d = Uint8List(n * 4);
    for (var k = 0; k < b.length; k++) {
      final s = b[k];
      for (var i = 0; i < n * 4; i += 4) {
        d[i + k] = s[i];
      }
    }
    for (var i = 3; i < n * 4; i += 4) {
      d[i] = 255;
    }
    return d;
  }

  /// 喷砂的颗粒：朝着灯的那面亮。四边多留一圈，接起来没有缝
  static Future<ui.Image> _grain() {
    const n = 128, m = n + 2;
    var s = 7;
    double r() => (s = s * 16807 % 2147483647) / 2147483647;
    final w = List.generate(n * n, (_) => r()), b = List.generate(n * n, (_) => r());
    double at(List<double> f, int x, int y) => f[(y + n) % n * n + (x + n) % n];
    final h = List.generate(n * n, (i) {
      final x = i % n, y = i ~/ n;
      return (at(w, x, y) * 4 + (at(w, x - 1, y) + at(w, x + 1, y) + at(w, x, y - 1) + at(w, x, y + 1)) * 2) / 12;
    });
    final d = Uint8List(m * m * 4);
    for (var y = 0; y < m; y++) {
      for (var x = 0; x < m; x++) {
        final u = (x - 1 + n) % n, v = (y - 1 + n) % n, i = (y * m + x) * 4;
        d[i] = (127.5 + 150 * (at(h, u + 1, v) - at(h, u - 1, v))).round().clamp(0, 255);
        d[i + 1] = (127.5 + 150 * (at(h, u, v + 1) - at(h, u, v - 1))).round().clamp(0, 255);
        d[i + 2] = (at(b, u, v) * 255).round();
        d[i + 3] = 255; // 透明度不能拿来存数：上传时会乘进颜色里
      }
    }
    final c = Completer<ui.Image>();
    ui.decodeImageFromPixels(d, m, m, ui.PixelFormat.rgba8888, c.complete);
    return c.future;
  }

  static Future<void> load() => _all ??= () async {
        try {
          final l = await Future.wait([_pack(['left.webp', 'right.webp', 'lamp.webp']), _read('light.webp'), _read('mask.png'), _pack(['near.webp', 'far.webp']), _read('wide.webp'), _grain()]);
          img.addAll(l);
          final t = Stopwatch()..start(), sh = (await ui.FragmentProgram.fromAsset('shaders/lamp.frag')).fragmentShader();
          if (Platform.isWindows || Platform.isAndroid) await TripArt.compiled();
          TripArt.note?.call('编译 lamp：${t.elapsedMilliseconds} 毫秒');
          for (var i = 0; i < img.length; i++) {
            sh.setImageSampler(i, img[i], filterQuality: FilterQuality.low);
          }
          shader = sh;
        } catch (e) {
          debugPrint('灯球用不了：$e');
          // 着色器或者哪张图读不出来：换成静止的湖，板用现成的那块钛
          try {
            photo = await _read('far.webp');
          } catch (_) {}
        }
        ready.value = true;
      }();
}

class _Spring {
  double x = 0, v = 0, to = 0;
  void go(double w, double h) {
    v += (w * w * (to - x) - 2 * w * v) * h;
    x += v * h;
  }

  void put(double k) {
    x = to = k;
    v = 0;
  }

  bool get still => (to - x).abs() < 0.002 * (1 + to.abs()) && v.abs() < 0.01 * (1 + to.abs());
}

/// 一块钛板
class LampPad {
  final int sx, sy;
  LampPad(this.sx, this.sy);
  double hit = 0, hitV = 0, hitTo = 0, lit = 1, litTo = 1, rx = 0, ry = 0;
  Matrix4 at = Matrix4.identity();

  /// 翻面：0 到 1 是翻半圈，前一半看见的是旧的字，后一半是新的
  double turn = 0, _turnV = 0, _wait = 0;
  int _way = 1;
  bool turning = false, before = false;
  double get angle => turning ? _way * math.pi * (turn < 0.5 ? turn : turn - 1) : 0;

  void _flip(int way, double wait) {
    if (before) return; // 还没翻过去：接着翻，翻过去就是最新的字
    if (turning) {
      // 翻到后一半时要再翻：从现在歪着的地方接着走
      final k = way == _way ? 1 : -1;
      turn = (turn - 1) * k;
      _turnV *= k;
    } else {
      turn = _turnV = 0;
      _wait = wait;
    }
    _way = way;
    turning = before = true;
  }

  void _stop() {
    turning = before = false;
    turn = _turnV = _wait = 0;
  }

  void _step(double h) {
    hitV += (420 * (hitTo - hit) - 26 * hitV) * h;
    hit += hitV * h;
    lit += (litTo - lit) * h * 5;
    if (!turning) return;
    if (_wait > 0) {
      _wait -= h;
      return;
    }
    _turnV += (150 * (1 - turn) - 17 * _turnV) * h;
    turn += _turnV * h;
    if (turn >= 0.5) before = false;
    if ((1 - turn).abs() < 0.003 && _turnV.abs() < 0.04) _stop();
  }

  bool get still => !turning && hitTo == 0 && hit.abs() < 0.004 && (lit - litTo).abs() < 0.02;
}

/// 四块板摆在哪、多大。照片里的机器：长边半长 275，短边半长 179，灯球半径 124
class LampFit {
  final Size size;
  final Offset c;
  final double u, v, z;
  final bool wide;
  const LampFit(this.size, this.c, this.u, this.v, this.z, this.wide);
  static const none = LampFit(Size.zero, Offset.zero, 0, 0, 1, false);

  /// top 到 bottom 是上面分页和下面提示中间空出来的地方
  factory LampFit.of(Size s, double top, double bottom) {
    // 分屏、窗口很矮的时候也留一点，不然板会反过来
    final h = math.max(48.0, (bottom - top) / 2), c = Offset(s.width / 2, math.max(top + 48, (top + bottom) / 2)), side = math.max(60.0, s.width / 2 - 13);
    if (s.width > s.height * 1.15) {
      final z = math.min(h / 179, side / 240);
      return LampFit(s, c, math.min(side, z * 330), h, z, true);
    }
    final z = math.min(side / 179, h / 240);
    return LampFit(s, c, math.min(side, z * 200), math.min(h, z * 400), z, false);
  }

  double get gap => 5 * z;

  /// 板比手机上的大多少，上面的字就跟着大多少
  double get say => (wide ? math.min((u - gap) / 300, (v - gap) / 165) : math.min((u - gap) / 178, (v - gap) / 270)).clamp(1.0, 1.72);

  /// 平板和电脑上，分页、底栏、提示这些条大一级
  static double up(Size s) => s.shortestSide < 600 ? 1 : (s.height > s.width ? 1.2 : 1.1);
  double get r => 124.1 * z;
  Rect rect(LampPad p) => Rect.fromLTRB(p.sx < 0 ? c.dx - u : c.dx + gap, p.sy < 0 ? c.dy - v : c.dy + gap, p.sx < 0 ? c.dx - gap : c.dx + u, p.sy < 0 ? c.dy - gap : c.dy + v);

  /// 手指在哪块板上（-1 都不在）。灯球和它周围那圈缝不算
  int pad(Offset o) {
    final d = o - c;
    if (d.distance < 133 * z || d.dx.abs() > u || d.dy.abs() > v || d.dx.abs() < gap || d.dy.abs() < gap) return -1;
    return (d.dy > 0 ? 2 : 0) + (d.dx > 0 ? 1 : 0);
  }
}

class Lamp {
  Lamp._();
  static final me = Lamp._();
  static final routes = RouteObserver<PageRoute<dynamic>>();

  final pads = [LampPad(-1, -1), LampPad(1, -1), LampPad(-1, 1), LampPad(1, 1)];
  final _x = _Spring(), _y = _Spring(), _r = _Spring(), _e = _Spring(), _w = _Spring(), _k = _Spring(), _d = _Spring(), _f = _Spring(), _b = _Spring(), _l = _Spring(), _g = _Spring();
  late final _all = [_x, _y, _r, _e, _w, _k, _d, _f, _b, _l, _g];
  LampFit fit = LampFit.none;
  Spot spot = Spot.home;
  double _yaw = 0, _yawV = 0, drag = 0, _pulse = 0;
  double _top = 0, _keys = 0;

  /// 说话声：_speak 是刚听到的，_loud 跟着它走——上去快，停了慢慢落
  double _speak = 0, _loud = 0;

  /// 一圈涟漪：走了几秒（-1 没有）、多大
  double _ring = -1, _power = 0;

  /// 手指按在灯球上
  double _touchTo = 0, _held = 0;

  /// 做事的时候灯球自己慢慢呼吸
  bool calm = false;
  bool _placed = false;

  /// 画完一帧加一：板上的字跟着它走
  final frame = ValueNotifier(0);
  final wake = ValueNotifier(0);

  Offset get ball => Offset(_x.x, _y.x - _l.x);

  /// 画出来多大：呼吸、说话声、手指按着都会变一点
  double get radius => _r.x * _swell;
  double get _swell => 1 + _b.x * 0.09 + _loud * 0.055 - _held * 0.018;

  /// 0 在四块板中间，1 已经穿过去了
  double get through => _k.x.clamp(0.0, 1.0);

  /// 四块板还看得见多少
  double get board => (1.15 - _k.x * 1.5).clamp(0.0, 1.0);

  void _touch() => _tell(wake);

  /// 没人看得见（切走了、开机时窗口还没露过面）：停下，不画
  bool asleep = false;
  void sleep(bool on) {
    if (asleep == on) return;
    asleep = on;
    _touch();
  }

  /// 正在搭页面的时候不能叫别人重画：等这一帧搭完再叫
  static void _tell(ValueNotifier<int> n) {
    final b = SchedulerBinding.instance;
    if (b.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      b.addPostFrameCallback((_) => n.value++);
      b.ensureVisualUpdate();
    } else {
      n.value++;
    }
  }

  /// 换地方
  void go(Spot s) {
    if (spot == s) return;
    spot = s;
    _l.to = 0;
    // 拖到一半、按到一半就换了地方：手指松开时不会再有人来告诉它
    drag = 0;
    release();
    if (s != Spot.home) focus(-1);
    aim();
  }

  /// 排版变了：重新算每个地方该停在哪。keys 是键盘占了多高
  void place(LampFit f, double top, {double keys = 0}) {
    final same = f.size == fit.size && f.c == fit.c && f.u == fit.u && f.v == fit.v && top == _top && keys == _keys;
    if (same) return;
    fit = f;
    _top = top;
    _keys = keys;
    aim(jump: !_placed);
    _placed = true;
  }

  /// 页面往上滚：灯球跟着一起走
  void scrolled(double o) {
    if (o == _l.x) return;
    _l.put(o);
    _touch();
    if (SceneView.still) _tell(frame);
  }

  /// 首页还没排过版（从别的页面打开的）：先按屏幕大小估一个
  void size(Size s, double top) {
    if (fit.size != s) place(LampFit.of(s, top + 72, s.height - 148), top);
  }

  /// 每个地方：灯球在哪、多大。字和输入框照着这个排，所以不用等灯球走到
  ({Offset c, double r}) at(Spot s) {
    final w = fit.size.width, h = fit.size.height, pane = (w * 0.40).clamp(340.0, 640.0);
    // 竖着的平板又高又宽：灯球大一点、低一点，不然下面空着一大半
    final tall = fit.size.shortestSide >= 600 && h > w * 1.15;
    ({Offset c, double r}) p(double x, double y, double r) => (c: Offset(x, y), r: r);
    switch (s) {
      case Spot.home:
        return p(fit.c.dx, fit.c.dy, fit.r);
      case Spot.listen:
        final r = tall ? math.min(w * 0.31, h * 0.19) : math.min(w * 0.33, h * 0.165), y = tall ? h * 0.32 : h * 0.225 + _top * 0.5;
        // 键盘出来以后剩下的地方放不下：灯球缩小、往上让，水面以下那一截可以被输入框挡住
        final room = h - _keys - 56 * LampFit.up(fit.size) - 18, k = math.min(r, math.max(30.0, (room - _top - 8) / 1.86));
        return p(w / 2, _keys > 0 ? math.min(y, math.max(_top + 8 + k, room - k * 0.86)) : y, _keys > 0 ? k : r);
      case Spot.think:
        return tall ? p(w / 2, h * 0.34, math.min(w * 0.26, h * 0.16)) : p(w / 2, h * 0.30, math.min(w * 0.27, h * 0.15));
      case Spot.answer:
        return tall ? p(w / 2, _top + h * 0.155, math.min(w * 0.16, h * 0.095)) : p(w / 2, _top + h * 0.095, math.min(w * 0.125, h * 0.06));
      case Spot.page || Spot.off:
        return w >= R.wide ? p(pane / 2 + 8, h * 0.36, math.min(pane * 0.24, h * 0.17)) : p(w / 2, _top + 58, 32);
      case Spot.run:
        return p(w / 2, h * 0.34, math.min(w * 0.34, h * 0.19));
    }
  }

  void aim({bool jump = false}) {
    final p = at(spot), wide = fit.size.width >= R.wide;
    // 亮一点 湖面 穿过去 周围亮度 字后面压暗
    final List<double> t = [
      p.c.dx, p.c.dy, p.r, //
      ...switch (spot) {
        Spot.home => const [0, 0, 0, 1, 0],
        Spot.listen => const [0.1, 1, 1, 1, 0],
        Spot.think => const [-0.35, 1, 1, 0.9, 0],
        Spot.answer => const [0, 1, 1, 0.9, 1],
        Spot.page || Spot.off => [0, 1, 1, wide ? 0.8 : 0.72, 1],
        Spot.run => const [0, 1, 1, 0.95, 0.9],
      },
    ];
    for (var i = 0; i < 8; i++) {
      jump ? _all[i].put(t[i]) : _all[i].to = t[i];
    }
    if (spot != Spot.run) _b.to = 0;
    _g.to = spot == Spot.think ? 1 : 0;
    if (jump || SceneView.still) settle();
    _touch();
  }

  /// 直接停到该在的地方（画面不动的时候、测试的时候）
  void settle() {
    for (final s in _all) {
      s.put(s.to);
    }
    for (final p in pads) {
      p.hit = p.hitTo;
      p.hitV = 0;
      p.lit = p.litTo;
      p._stop();
    }
    _held = _touchTo;
    _yaw = _yawV = _pulse = _speak = _loud = 0;
    _ring = -1;
    _pose();
    _tell(frame);
  }

  /// 亮一下
  void kick([double a = 0.6]) {
    _pulse = math.max(_pulse, a);
    _touch();
  }

  /// 说话声、打字：水面跟着起纹
  void speak(double a) {
    _speak = math.max(_speak, a.clamp(0.0, 1.0));
    _touch();
  }

  /// 水面上走出去一圈
  void ripple([double a = 0.6]) {
    _ring = 0;
    _power = a;
    _touch();
  }

  /// 回答出来那一下：亮起来，水面一圈涟漪
  void bloom() {
    _pulse = math.max(_pulse, 1.5);
    ripple(1);
  }

  /// 换一页：反光扫过去
  void turn(int d) {
    _yawV += d * 2.2;
    kick(0.5);
  }

  /// 换分页：四块板挨个翻过去，转着圈来
  void flip(int d) {
    _yawV += d * 1.1;
    kick(0.5);
    const order = [0, 1, 3, 2];
    for (var k = 0; k < 4; k++) {
      pads[order[k]]._flip(d, k * 0.07 + 0.001);
    }
    _touch();
  }

  /// 点成了：点得再快也看得见它沉一下
  void tap(int i) {
    pads[i].hitV = math.max(pads[i].hitV, 15);
    _touch();
  }

  /// 键盘走到哪块（-1 都没有）：那块亮着
  void focus(int i) {
    for (var k = 0; k < 4; k++) {
      pads[k].litTo = k == i ? 1.75 : 1;
    }
    _touch();
  }

  /// 按住哪块、按在哪（-0.5 到 0.5）
  void press(int i, Offset at) {
    pads[i]
      ..hitTo = 1
      ..rx = at.dy * -7
      ..ry = at.dx * 7;
    _touch();
  }

  /// 按在灯球上：它也往里收一点
  void pressBall() {
    _touchTo = 1;
    kick(0.4);
  }

  void release() {
    for (final p in pads) {
      p.hitTo = 0;
    }
    _touchTo = 0;
    _touch();
  }

  /// 跟着呼吸变大变小：-1 到 1
  set breathe(double v) {
    _b.to = v;
    _touch();
  }

  bool get moving =>
      _placed &&
      (_all.any((s) => !identical(s, _b) && !s.still) ||
          _pulse > 0.02 ||
          _speak > 0.02 ||
          _loud > 0.02 ||
          _ring >= 0 ||
          drag != 0 ||
          _yaw.abs() > 0.004 ||
          _yawV.abs() > 0.02 ||
          (_held - _touchTo).abs() > 0.02 ||
          pads.any((p) => !p.still));

  /// 说话那几个地方灯球自己在喘气：听的时候匀一点，想的时候又慢又深
  double? get _breath => switch (spot) {
        Spot.run when calm => math.sin(SceneClock.t * 0.63) * 0.9,
        Spot.listen => math.sin(SceneClock.t * 1.35) * 0.24 * (1 - _loud).clamp(0.0, 1.0),
        Spot.think => math.sin(SceneClock.t * 0.85) * 0.5,
        Spot.answer => math.sin(SceneClock.t * 1.1) * 0.16,
        _ => null,
      };

  void step(double dt) {
    final n = math.max(1, (dt / 0.012).ceil()), h = dt / n;
    _b.to = _breath ?? _b.to;
    for (var i = 0; i < n; i++) {
      for (final s in _all) {
        s.go(identical(s, _b) || identical(s, _g) ? 2.6 : 5.2, h);
      }
      for (final p in pads) {
        p._step(h);
      }
      _yawV += (14 * (drag - _yaw) - 5.4 * _yawV) * h;
      _yaw += _yawV * h;
      _loud += (_speak - _loud) * (1 - math.exp(-h * (_speak > _loud ? 13 : 2.4)));
      _held += (_touchTo - _held) * (1 - math.exp(-h * 16));
      _speak *= math.exp(-h * 5);
    }
    _pulse *= math.exp(-dt * 3.2);
    if (_ring >= 0 && (_ring += dt) > 4.2) _ring = -1;
    _pose();
    frame.value++;
  }

  double _sx = 0, _sy = 0;
  void _pose() {
    final t = SceneClock.t, still = SceneView.still, k = _k.x;
    _sx = (still ? 0 : math.sin(t * 0.42) * 0.045) + _yaw + Tilt.now.dx * 0.12;
    _sy = (still ? 0 : math.cos(t * 0.33) * 0.03) - Tilt.now.dy * 0.08;
    const deg = math.pi / 180;
    for (final p in pads) {
      // 镜头往前走：四块从身边擦过去；按下去的那块陷进去、歪一点
      final m = Matrix4.identity()
        ..setEntry(3, 2, -1 / 1000)
        ..translateByDouble(p.sx * k * fit.size.width * 0.30, p.sy * k * fit.size.height * 0.16, k * 420, 1)
        ..rotateX(-_sy * 57 * deg)
        ..rotateY((_sx * 57 + p.sx * k * 26) * deg);
      final a = p.angle;
      if (p.hit.abs() > 0.002 || a != 0) {
        final b = fit.rect(p), r = b.center - fit.c;
        m
          // 翻的时候往里让半块板那么深：靠前的那条边不会戳出来碰到旁边
          ..translateByDouble(r.dx, r.dy, -22 * fit.z * p.hit - math.sin(a.abs()) * b.width * 0.5, 1)
          ..rotateX(p.rx * p.hit * deg)
          ..rotateY(p.ry * p.hit * deg + a)
          ..translateByDouble(-r.dx, -r.dy, 0, 1);
      }
      p.at = m;
    }
  }

  /// 屏幕上的点倒推回板面要用的 8 个数
  static List<double> _undo(Matrix4 m, double f) {
    final s = m.storage;
    // 正着：屏幕 = (a·q)/(c·q)。只取 x、y、w 三行，z 是 0
    final a = s[0], b = s[4], c = s[12] * f, d = s[1], e = s[5], g = s[13] * f, h = s[3] / f, i = s[7] / f, j = s[15];
    final x = e * j - g * i, y = -(d * j - g * h), z = d * i - e * h, det = a * x + b * y + c * z;
    final q = [x, c * i - b * j, b * g - c * e, y, a * j - c * h, c * d - a * g, z, b * h - a * i, a * e - b * d];
    final k = det.abs() < 1e-9 || q[8] == 0 ? 0.0 : 1 / q[8];
    return [for (var n = 0; n < 8; n++) q[n] * k];
  }

  /// 把数喂给着色器。f：一个逻辑像素画成几个
  void feed(ui.FragmentShader sh, double w, double h, double f, double dots) {
    final t = SceneClock.t, still = SceneView.still, br = _b.x;
    final s = ((still ? 0.3 : math.sin(t * 0.31) * 0.75) + _sx * 5).clamp(-1.15, 1.15);
    final lamp = (0.90 + (still ? 0 : math.sin(t * 0.9) * 0.05)) * (1 + _e.x + _pulse * 0.22 + _loud * 0.30 + br * 0.16);
    final v = <double>[
      w, h, still ? 9 : t % 14400, through, //
      0.27 - 0.22 * s, 0.27 + 0.22 * s, lamp, fit.wide ? 1 : 0,
      _x.x * f, (_y.x - _l.x) * f, math.max(8, radius) * f, (_w.x * 1.6 - 0.3).clamp(0.0, 1.0),
      _sx * 2.2, _sy * 2.2, _d.x, _f.x,
      fit.c.dx * f, fit.c.dy * f, _loud * 1.3 + math.min(_pulse, 1) * 0.5, dots / f,
      fit.u * f, fit.v * f, fit.z * f, board,
    ];
    for (final p in pads) {
      final q = _undo(p.at, f);
      // 翻到斜着的时候正好对着灯，亮一下
      v.addAll([q[0], q[1], q[2], q[3], q[4], q[5], p.hit.clamp(0.0, 1.2), q[7], q[6], p.lit + p.hit * 0.45 + 0.9 * math.sin(p.angle.abs() * 2).clamp(0.0, 1.0)]);
    }
    final ring = _ring < 0 ? 0.0 : _power * math.exp(-_ring * 0.85) * (_ring / 0.15).clamp(0.0, 1.0);
    v.addAll([_g.x.clamp(0.0, 1.0), 0.7 + math.max(0, _ring) * 2.1, ring, 0]);
    for (var i = 0; i < v.length; i++) {
      sh.setFloat(i, v[i]);
    }
  }
}

/// 一帧画多少个点才跟得上。慢了就少画；快了再多画一点——多画以后马上又慢的话，下次等久一倍再试，不来回跳
class LampPace {
  LampPace(this.dots, this.limit);
  double dots;
  final double limit;
  final _ms = <double>[];
  int _good = 0, _need = 1;

  /// 画完一帧记一笔，改了清晰度就返回 true
  bool add(double ms, double drawn) {
    if (drawn > dots * 1.1) return false; // 还是上一个清晰度画的
    _ms.add(ms);
    if (_ms.length < 16 && !(_ms.length >= 5 && _ms.reduce((a, b) => a + b) > 500)) return false;
    _ms.sort();
    final m = _ms[_ms.length ~/ 2], was = dots;
    _ms.clear();
    if (m > limit) {
      dots = math.max(3.0e5, drawn * (limit * 0.8 / m).clamp(0.3, 0.85));
      _good = 0;
      _need = math.min(_need * 4, 1024);
    } else if (m < limit * 0.4 && was < 5e6 && drawn > was * 0.9 && ++_good >= _need) {
      dots = was * 1.2;
      _good = 0;
    }
    return dots != was;
  }
}

/// 垫在所有页面后面的那一层
class LampStage extends StatefulWidget {
  final Widget child;
  const LampStage({super.key, required this.child});
  static bool of(BuildContext c) => c.getElementForInheritedWidgetOfExactType<_LampHere>() != null;
  @override
  State<LampStage> createState() => _LampStageState();
}

class _LampHere extends InheritedWidget {
  const _LampHere({required super.child});
  @override
  bool updateShouldNotify(_LampHere old) => false;
}

class _LampStageState extends State<LampStage> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker ticker = createTicker((_) => _tick());
  Timer? beat, patience;
  double last = -1, born = -1;

  /// 开场的黑幕还在不在。盖在字的上面：不然字先出来，板还没亮，字就悬在黑里
  bool dark = true, tired = false;
  Lamp get l => Lamp.me;

  // 清晰度：显卡跟不上就少画一点再放大。动的时候和停着的时候分开算
  static final _pace = [LampPace(2.6e6, 14.5), LampPace(4.0e6, 14.0)];
  final _drawn = <int, (int, double)>{};
  double scaleOf(double dots) => math.min(1, math.sqrt(_pace[l.moving ? 0 : 1].dots / dots));
  void drew(double dots) {
    if (_drawn.length > 200) _drawn.clear();
    _drawn[ui.PlatformDispatcher.instance.frameData.frameNumber] = (l.moving ? 0 : 1, dots);
  }

  void _timing(List<ui.FrameTiming> list) {
    for (final t in list) {
      final d = _drawn.remove(t.frameNumber);
      if (d == null) continue;
      final p = _pace[d.$1], ms = t.rasterDuration.inMicroseconds / 1000;
      if (p.add(ms, d.$2)) TripArt.note?.call('灯球画一帧 ${ms.toStringAsFixed(1)} 毫秒，${(d.$2 / 1e6).toStringAsFixed(2)} → ${(p.dots / 1e6).toStringAsFixed(2)} 百万点');
    }
  }

  @override
  void initState() {
    super.initState();
    Tilt.listen();
    unawaited(LampArt.load());
    // 图一直读不完：字先出来，能用要紧
    patience = Timer(const Duration(milliseconds: 1500), () {
      if (mounted && !LampArt.ready.value) setState(() => tired = true);
    });
    LampArt.ready.addListener(_wake);
    l.wake.addListener(_wake);
    SceneView.stillness.addListener(_wake);
    WidgetsBinding.instance.addObserver(this);
    SchedulerBinding.instance.addTimingsCallback(_timing);
  }

  @override
  void dispose() {
    LampArt.ready.removeListener(_wake);
    l.wake.removeListener(_wake);
    SceneView.stillness.removeListener(_wake);
    WidgetsBinding.instance.removeObserver(this);
    SchedulerBinding.instance.removeTimingsCallback(_timing);
    beat?.cancel();
    patience?.cancel();
    ticker.dispose();
    super.dispose();
  }

  bool get still => SceneView.still || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  /// 切到后台：节拍也停。守护开着时这个进程一直在，不停的话它在后面一秒响 30 次
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) => l.sleep(s == AppLifecycleState.hidden || s == AppLifecycleState.paused || s == AppLifecycleState.detached);

  /// 系统里把动画关掉或打开了
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wake();
  }

  /// 动的时候跟着屏幕刷新；停着时 30 帧就够；盖住了、切走了就不画
  void _wake() {
    if (!mounted) return;
    if (still || l.asleep || l.spot == Spot.off) {
      ticker.stop();
      beat?.cancel();
      beat = null;
      if (still) l.settle();
      return;
    }
    if (l.moving) {
      beat?.cancel();
      beat = null;
      if (!ticker.isActive) {
        last = -1;
        ticker.start();
      }
    } else {
      ticker.stop();
      beat ??= Timer.periodic(const Duration(milliseconds: 33), (_) => _slow());
    }
  }

  int _n = 0;
  void _slow() {
    final b = SchedulerBinding.instance;
    if (!b.framesEnabled || !mounted) return;
    if (b.lifecycleState == AppLifecycleState.inactive && ++_n % 4 != 0) return;
    _tick();
  }

  double _most = 0.05;
  void _tick() {
    final now = SceneClock.t, gap = last < 0 ? 0.0 : now - last, dt = math.min(gap, _most);
    _most = gap > 0.05 ? math.min(_most * 1.6, 0.4) : 0.05; // 偶尔卡一下不跳；一直慢就按真的时间走
    last = now;
    Tilt.step();
    l.step(dt);
    if (dark && born >= 0 && now - born > _dawn) setState(() => dark = false);
    final n = now * 30 ~/ 1;
    if (n != Art.pulse.value) Art.pulse.value = n;
    if (l.moving != ticker.isActive) _wake();
  }

  @override
  Widget build(BuildContext context) {
    final m = MediaQuery.of(context);
    l.size(m.size, m.padding.top);
    return _LampHere(
      child: Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(size: Size.infinite, isComplex: true, willChange: true, painter: _LampPainter(this, m.devicePixelRatio))),
        widget.child,
        if (dark && !tired && !still && l.spot != Spot.off) IgnorePointer(child: CustomPaint(size: Size.infinite, painter: _Dawn(this))),
      ]),
    );
  }
}

const _dawn = 0.9;

/// 第一次打开：板、光球和字一起从黑里亮起来
class _Dawn extends CustomPainter {
  final _LampStageState s;
  _Dawn(this.s) : super(repaint: Listenable.merge([s.l.frame, LampArt.ready]));

  @override
  void paint(Canvas canvas, Size size) {
    final a = s.born < 0 ? 0.0 : ((SceneClock.t - s.born) / _dawn).clamp(0.0, 1.0);
    canvas.drawRect(Offset.zero & size, Paint()..color = Color.fromRGBO(0, 0, 0, 1 - a * a * (3 - 2 * a)));
  }

  @override
  bool shouldRepaint(_Dawn old) => false;
}

class _LampPainter extends CustomPainter {
  final _LampStageState s;
  final double dpr;
  _LampPainter(this.s, this.dpr) : super(repaint: Listenable.merge([s.l.frame, LampArt.ready, Slab.ready]));

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size, l = s.l;
    canvas.drawRect(all, Paint()..color = Colors.black);
    if (size.isEmpty || l.spot == Spot.off || !LampArt.ready.value) return;
    if (s.born < 0) s.born = SceneClock.t;
    final sh = LampArt.shader;
    if (sh == null) return _plain(canvas, size);
    final dots = size.width * size.height * dpr * dpr, k = SceneView.still ? 1.0 : s.scaleOf(dots), small = k < 0.98;
    s.drew(dots * (small ? k * k : 1));
    if (small) {
      final f = dpr * k, w = (size.width * f).floorToDouble(), h = (size.height * f).floorToDouble();
      l.feed(sh, w, h, f, f);
      final rec = ui.PictureRecorder();
      Canvas(rec).drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..shader = sh);
      final pic = rec.endRecording(), im = pic.toImageSync(w.toInt(), h.toInt());
      canvas.drawImageRect(im, Rect.fromLTWH(0, 0, w, h), all, Paint()..filterQuality = FilterQuality.low);
      pic.dispose();
      im.dispose();
    } else {
      l.feed(sh, size.width, size.height, 1, dpr);
      canvas.drawRect(all, Paint()..shader = sh);
    }
  }

  /// 着色器用不了：静止的湖，灯球对准该在的地方；首页的四块板用卡片那块钛
  void _plain(Canvas canvas, Size size) {
    final i = LampArt.photo, l = s.l, r = l.radius, k = r / 77.5;
    if (i == null) {
      canvas.drawCircle(l.ball, r, Paint()..color = const Color(0xFFD9DCDE));
    } else {
      canvas.drawImageRect(i, Rect.fromLTWH(0, 0, i.width * 1.0, i.height * 1.0), Rect.fromLTWH(l.ball.dx - 469.9 * k, l.ball.dy - 350.6 * k, i.width * k, i.height * k), Paint()..filterQuality = FilterQuality.medium);
    }
    if (l.board <= 0.01) return;
    unawaited(Slab.load());
    final f = l.fit, hole = Path()..addOval(Rect.fromCircle(center: f.c, radius: 133 * f.z));
    canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, l.board));
    canvas.clipPath(Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), hole));
    for (final p in l.pads) {
      canvas
        ..save()
        ..translate(f.c.dx, f.c.dy)
        ..transform(p.at.storage)
        ..translate(-f.c.dx, -f.c.dy);
      Slab.paint(canvas, f.rect(p), 'plate', radius: 24 * f.z, light: 0.66 * p.lit.clamp(1.0, 1.4));
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LampPainter o) => true;
}

/// 放在一页的最外面：这一页在最上面时，灯球就去它说的地方
class LampSpot extends StatefulWidget {
  final Spot spot;
  final Widget child;
  const LampSpot(this.spot, {super.key, required this.child});
  @override
  State<LampSpot> createState() => _LampSpotState();
}

class _LampSpotState extends State<LampSpot> with RouteAware {
  ModalRoute<dynamic>? route;

  /// 现在开着的都在这：一页被直接拿掉（不是返回）时，由露出来的那一页把灯球接回去
  static final _on = <_LampSpotState>[];

  @override
  void initState() {
    super.initState();
    _on.add(this);
  }

  void _go() {
    if (mounted && LampStage.of(context) && (route?.isCurrent ?? true)) Lamp.me.go(widget.spot);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = ModalRoute.of(context);
    if (r != route) {
      Lamp.routes.unsubscribe(this);
      route = r;
      if (r is PageRoute<dynamic>) Lamp.routes.subscribe(this, r);
      _go();
    }
  }

  @override
  void didUpdateWidget(LampSpot old) {
    super.didUpdateWidget(old);
    if (old.spot != widget.spot) _go();
  }

  @override
  void didPopNext() => _go();

  @override
  void dispose() {
    Lamp.routes.unsubscribe(this);
    _on.remove(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _on.where((x) => x.mounted && (x.route?.isCurrent ?? false)).lastOrNull?._go());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
