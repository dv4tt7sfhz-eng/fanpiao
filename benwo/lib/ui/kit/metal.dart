// 材质：每一块面、每一个按钮都是照片里的那块钛。四个角按照片原样，中间拉开。
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'scene.dart';
import 'tokens.dart';

enum Stuff { titanium, dark }

/// 一张照片怎么拉：角占几个像素，照片里的圆角多大
class _Cut {
  final String file;
  final Rect mid;
  final double r;
  const _Cut(this.file, this.mid, this.r);
}

class Slab {
  static const _cuts = {
    'plate': _Cut('plate', Rect.fromLTRB(82, 82, 270, 230), 78),
    'pill': _Cut('pill', Rect.fromLTRB(80, 77, 380, 79), 78),
    'steel': _Cut('steel', Rect.fromLTRB(101, 98, 361, 100), 99),
    'ring': _Cut('ring', Rect.zero, 78),
    'coin': _Cut('coin', Rect.zero, 80),
  };
  static final _img = <String, ui.Image>{};
  static ui.Image? _speck;
  static Future<void>? _all;

  /// 照片读好了，等着画的都重画一次
  static final ready = ValueNotifier(false);

  static Future<void> load() => _all ??= () async {
        for (final e in _cuts.entries) {
          final i = await Art.load('lamp/${e.value.file}.webp');
          if (i != null) _img[e.key] = i;
        }
        _speck = await _specks();
        ready.value = true;
      }();

  /// 喷砂的细颗粒，铺在卡片上
  static Future<ui.Image> _specks() {
    const n = 128;
    final r = math.Random(7), h = List.generate(n * n, (_) => r.nextDouble()), d = Uint8List(n * n * 4);
    double at(int x, int y) => h[(y + n) % n * n + (x + n) % n];
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final v = (at(x - 1, y) - at(x + 1, y) + at(x, y - 1) - at(x, y + 1)) * 62 + (r.nextDouble() > 0.985 ? 60 : 0), i = (y * n + x) * 4, a = (v.abs() * 0.55).clamp(0, 70).round();
        d[i] = d[i + 1] = d[i + 2] = v > 0 ? a : 0; // 透明的图，颜色要先乘好透明度
        d[i + 3] = a;
      }
    }
    final c = Completer<ui.Image>();
    ui.decodeImageFromPixels(d, n, n, ui.PixelFormat.rgba8888, c.complete);
    return c.future;
  }

  static void paint(Canvas c, Rect r, String kind, {double radius = R.card, double light = 1, double opacity = 1, bool grain = false}) {
    if (r.isEmpty) return;
    final cut = _cuts[kind]!, i = _img[kind], v = (light * 255).round().clamp(0, 255);
    final round = kind != 'plate', corner = round ? r.shortestSide / 2 : math.min(radius, r.shortestSide / 2 * 0.94);
    final p = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, opacity)
      ..colorFilter = v == 255 ? null : ColorFilter.mode(Color.fromARGB(255, v, v, v), BlendMode.modulate);
    if (i == null) {
      // 照片还没读出来（或者读不出来）：先是一块平的
      final g = kind == 'steel' || kind == 'coin' ? 0xB8 : 0x4A;
      c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(corner)), Paint()..color = Color.fromRGBO(g * v ~/ 255, g * v ~/ 255, g * v ~/ 255, opacity));
      return;
    }
    if (cut.mid.isEmpty) return c.drawImageRect(i, Rect.fromLTWH(0, 0, i.width * 1.0, i.height * 1.0), r, p);
    final k = corner / cut.r;
    c.save();
    c.translate(r.left, r.top);
    c.scale(k);
    c.drawImageNine(i, cut.mid, Rect.fromLTWH(0, 0, r.width / k, r.height / k), p);
    c.restore();
    final s = _speck;
    if (!grain || s == null) return;
    const m = 0.336;
    c.drawRRect(
        RRect.fromRectAndRadius(r.deflate(1), Radius.circular(corner - 1)),
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, 0.36 * opacity)
          ..shader = ImageShader(s, TileMode.repeated, TileMode.repeated, Float64List.fromList([m, 0, 0, 0, 0, m, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])));
  }
}

/// 一块金属。titanium 是亮的拉丝（主按钮、选中），dark 是暗的喷砂（卡片、别的按钮）
class Metal extends StatelessWidget {
  final Stuff stuff;

  /// 圆角。null 是两头圆的胶囊
  final double? radius;
  final Widget? child;
  final double light;

  /// 进度：0 到 1，左边这一截颜色深一点（「什么都不按就开始」）
  final double fill;
  const Metal({super.key, this.stuff = Stuff.titanium, this.radius, this.child, this.light = 1, this.fill = 0});

  @override
  Widget build(BuildContext context) {
    unawaited(Slab.load());
    return CustomPaint(painter: _MetalPainter(stuff, radius, light, fill), child: child);
  }
}

class _MetalPainter extends CustomPainter {
  final Stuff stuff;
  final double? radius;
  final double light, fill;
  _MetalPainter(this.stuff, this.radius, this.light, this.fill) : super(repaint: Slab.ready);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size, bright = stuff == Stuff.titanium, round = (size.width - size.height).abs() < 0.5;
    if (radius != null) {
      Slab.paint(canvas, r, 'plate', radius: radius!, light: light * 0.66, grain: true);
    } else {
      Slab.paint(canvas, r, bright ? (round ? 'coin' : 'steel') : (round ? 'ring' : 'pill'), light: bright ? light : light * 0.62);
    }
    if (fill > 0) {
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(r, Radius.circular(size.height / 2)));
      canvas.drawRect(Rect.fromLTWH(0, 0, r.width * fill, r.height), Paint()..color = const Color(0x52101418));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MetalPainter o) => o.fill != fill || o.light != light || o.stuff != stuff || o.radius != radius;
}

/// 弹窗、输入框这些系统零件的边：只画照片里那一圈亮边，不盖住里面的字
class SlabBorder extends OutlinedBorder {
  final double radius;
  const SlabBorder(this.radius);
  RRect _r(Rect r) => RRect.fromRectAndRadius(r, Radius.circular(math.min(radius, r.shortestSide / 2)));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(_r(rect));
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(_r(rect));
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final r = _r(rect);
    canvas.save();
    canvas.clipPath(Path.combine(PathOperation.difference, Path()..addRRect(r), Path()..addRRect(r.deflate(1.6))));
    Slab.paint(canvas, rect, 'plate', radius: radius, light: 0.8);
    canvas.restore();
  }

  @override
  SlabBorder copyWith({BorderSide? side}) => this;
  @override
  ShapeBorder scale(double t) => SlabBorder(radius * t);
  @override
  bool operator ==(Object other) => other is SlabBorder && other.radius == radius;
  @override
  int get hashCode => radius.hashCode;
}

/// 开关：关着是一道暗槽，开了槽里亮起来
class Flip extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  const Flip({super.key, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) => Semantics(
        toggled: value,
        enabled: onChanged != null,
        container: true,
        child: MouseRegion(
          cursor: onChanged == null ? MouseCursor.defer : SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onChanged == null
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    onChanged!(!value);
                  },
            child: Opacity(
              opacity: onChanged == null ? 0.4 : 1,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: value ? 1 : 0),
                duration: MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : M.normal,
                curve: M.curve,
                builder: (_, v, _) => CustomPaint(size: const Size(56, 34), painter: _FlipPainter(v)),
              ),
            ),
          ),
        ),
      );
}

class _FlipPainter extends CustomPainter {
  final double v;
  _FlipPainter(this.v) : super(repaint: Slab.ready);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size, slot = RRect.fromRectAndRadius(r.deflate(2), Radius.circular(size.height / 2));
    Slab.paint(canvas, r, 'pill', light: 0.5);
    canvas.drawRRect(slot, Paint()..color = Color.lerp(const Color(0xF2060708), const Color(0xFFEDEFF1), v)!);
    // 槽比面低：上沿有影子
    canvas.save();
    canvas.clipRRect(slot);
    canvas.drawRRect(slot.shift(const Offset(0, -2)).inflate(2), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5)
      ..color = const Color(0x8C000000));
    canvas.restore();
    final d = size.height - 8, x = 4 + (size.width - size.height) * v, k = Rect.fromLTWH(x, 4, d, d);
    canvas.drawCircle(k.center + const Offset(0, 1.5), d / 2, Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2)
      ..color = const Color(0xA6000000));
    Slab.paint(canvas, k, v > 0.5 ? 'ring' : 'coin', light: v > 0.5 ? 0.8 : 0.95);
  }

  @override
  bool shouldRepaint(_FlipPainter o) => o.v != v;
}

/// 带说明的一行开关
class FlipRow extends StatelessWidget {
  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry contentPadding;
  const FlipRow({super.key, required this.title, this.subtitle, required this.value, this.onChanged, this.contentPadding = const EdgeInsets.symmetric(horizontal: 16)});

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: ListTile(contentPadding: contentPadding, title: title, subtitle: subtitle, enabled: onChanged != null, onTap: onChanged == null ? null : () => onChanged!(!value), trailing: Flip(value: value, onChanged: onChanged)),
      );
}

/// 做完没做完的小圆：没做完是一个浅坑，做完嵌进一颗银的
class Tick extends StatelessWidget {
  final bool done;
  final double size;
  const Tick(this.done, {super.key, this.size = 28});
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: M.fast,
        child: done
            ? Metal(key: const ValueKey(true), child: SizedBox(width: size, height: size, child: Icon(Icons.check_rounded, size: size * 0.64, color: kOnAccent)))
            : DecoratedBox(
                key: const ValueKey(false),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x47000000), border: Border.fromBorderSide(BorderSide(color: Color(0x80FFFFFF), width: 1.4))),
                child: SizedBox(width: size, height: size),
              ),
      );
}

/// 几个里面挑：选中的是亮的拉丝银，没选的是暗的
class Pick extends StatelessWidget {
  final Widget label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final double height;
  const Pick({super.key, required this.label, required this.selected, this.onSelected, this.height = 42});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        child: Press(
          onTap: onSelected == null ? null : () => onSelected!(!selected),
          child: Metal(
            stuff: selected ? Stuff.titanium : Stuff.dark,
            child: Container(
              constraints: BoxConstraints(minHeight: height, minWidth: height),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: DefaultTextStyle.merge(
                    textAlign: TextAlign.center,
                    style: Tx.callout.copyWith(height: 1.25, color: selected ? kOnAccent : const Color(0xFFC6CACD), fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
                    child: label),
              ),
            ),
          ),
        ),
      );
}
