// 每个功能页的骨架：上面一张会动的画面，标题压在画面下沿，内容接着往下滚；宽屏时画面在左边一栏。
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'liquid.dart';
import 'scene.dart';
import 'tokens.dart';
import 'trip.dart';

/// 压在画面上的字：加一层很软的暗影，亮的地方也看得清
const kOnScene = [Shadow(color: Color(0x99060709), blurRadius: 22), Shadow(color: Color(0x59060709), blurRadius: 5)];

/// 圆形玻璃按钮（返回、右上角的操作）
class RoundGlass extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback? onTap;
  const RoundGlass(this.icon, {super.key, required this.tip, this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: Press(
          onTap: onTap,
          child: LiquidGlass(radius: 22, bend: 8, child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 20, color: Bw.of(context).ink))),
        ),
      );
}

class ScenePage extends StatefulWidget {
  final String scene;
  final String title;
  /// 标题下面一句话
  final String? line;
  final List<Widget> children;
  /// 很长的列表：接在 children 后面，滚到哪里造到哪里
  final int? itemCount;
  final IndexedWidgetBuilder? itemBuilder;
  /// 右上角
  final List<Widget> actions;
  /// 放在画面里、标题上面的大东西（计时、数字）
  final Widget? head;
  /// 固定在底下的按钮
  final Widget? bottom;
  final Future<void> Function()? onRefresh;
  final SceneControl? control;
  /// 内容从屏幕多高的地方开始
  final double hero;
  final EdgeInsets padding;
  /// 自己当一个标签页（不要返回键、底下给标签栏留位置）
  final bool root;
  /// 宽屏时一栏放不下的换成两栏
  final double column;
  const ScenePage({
    super.key,
    required this.scene,
    required this.title,
    required this.children,
    this.itemCount,
    this.itemBuilder,
    this.line,
    this.actions = const [],
    this.head,
    this.bottom,
    this.onRefresh,
    this.control,
    this.hero = 0.36,
    this.padding = const EdgeInsets.symmetric(horizontal: R.page),
    this.root = false,
    this.column = R.column,
  });

  @override
  State<ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends State<ScenePage> {
  final scroll = ScrollController();
  static const _bright = {'blank', 'meet', 'report', 'urge', 'habit'};

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  double get _off => scroll.hasClients && scroll.positions.length == 1 ? scroll.offset : 0;

  Widget _title(Bw t, {double size = 34}) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (widget.head != null) ...[widget.head!, const SizedBox(height: 14)],
        Text(widget.title, style: Tx.largeTitle.copyWith(color: t.ink, fontSize: size, shadows: kOnScene)),
        if (widget.line != null && widget.line!.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(widget.line!, style: Tx.body.copyWith(color: t.ink.withValues(alpha: 0.86), shadows: kOnScene))),
      ]);

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final size = MediaQuery.sizeOf(context), pad = MediaQuery.paddingOf(context);
    final wide = size.width >= R.wide;
    final canPop = !widget.root && (ModalRoute.of(context)?.canPop ?? false);
    final back = canPop ? RoundGlass(CupertinoIcons.back, tip: '返回', onTap: () => Navigator.of(context).maybePop()) : null;
    final fade = _bright.contains(widget.scene) ? const [0.12, 0.94, 1.0, 1.0] : const [0.30, 0.95, 1.0, 1.0];
    final foot = widget.bottom == null ? 0.0 : 84.0;
    final behind = TripBehind.of(context); // 后面就是那个地方，不用再画一张

    Widget list(EdgeInsets p, Widget? first) {
      final fixed = [?first, for (final c in widget.children) Padding(padding: widget.padding, child: c)];
      final more = widget.itemBuilder;
      Widget l = more == null
          ? ListView(controller: scroll, physics: const AlwaysScrollableScrollPhysics(), padding: p, children: fixed)
          : ListView.builder(
              controller: scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: p,
              itemCount: fixed.length + (widget.itemCount ?? 0),
              itemBuilder: (c, i) => i < fixed.length ? fixed[i] : Padding(padding: widget.padding, child: more(c, i - fixed.length)),
            );
      if (widget.onRefresh != null) l = RefreshIndicator(onRefresh: widget.onRefresh!, color: kAccent, edgeOffset: wide ? 40 : size.height * widget.hero * 0.6, child: l);
      return l;
    }

    if (wide) {
      final pane = (size.width * 0.40).clamp(340.0, 640.0);
      final page = Scaffold(
        backgroundColor: behind ? Colors.transparent : t.canvas,
        body: Row(children: [
          SizedBox(
            width: pane,
            child: Stack(fit: StackFit.expand, children: [
              if (!behind) SceneView(widget.scene, fit: SceneFit.side, control: widget.control),
              Positioned(left: 44, right: 28, bottom: 48 + pad.bottom, child: _title(t, size: 40)),
              if (back != null) Positioned(left: 24, top: 24 + pad.top, child: back),
            ]),
          ),
          Expanded(
            child: Stack(children: [
              Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: widget.column + 40),
                  child: list(EdgeInsets.fromLTRB(0, (widget.actions.isEmpty ? 44 : 84) + pad.top, 0, 56 + foot + pad.bottom), null),
                ),
              ),
              if (widget.actions.isNotEmpty) Positioned(right: 28, top: 24 + pad.top, child: Row(spacing: 10, children: widget.actions)),
              if (widget.bottom != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 118 + pad.bottom,
                  child: IgnorePointer(
                      child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.45], colors: [t.canvas.withValues(alpha: 0), t.canvas])))),
                ),
              if (widget.bottom != null)
                Positioned(left: 0, right: 0, bottom: 24 + pad.bottom, child: Center(child: SizedBox(width: math.min(widget.column, size.width - pane - 48), child: widget.bottom))),
            ]),
          ),
        ]),
      );
      if (!behind) return page;
      return DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(stops: const [0.10, 0.46, 1], colors: [t.canvas.withValues(alpha: 0.10), t.canvas.withValues(alpha: 0.90), t.canvas.withValues(alpha: 0.94)])),
        child: page,
      );
    }

    final paneH = math.min(size.width * 4 / 3, size.height * 0.74);
    final heroH = math.max(size.height * widget.hero, pad.top + 170);
    return Scaffold(
      backgroundColor: behind ? Colors.transparent : t.canvas,
      body: Stack(children: [
        if (behind)
          // 滚下去时，后面的地方慢慢沉进黑里
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: scroll,
                builder: (_, _) {
                  final k = (_off / (size.height * 0.5)).clamp(0.0, 1.0);
                  return DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, widget.hero * 0.9, widget.hero + 0.22, 1], colors: [
                    t.canvas.withValues(alpha: 0.10 + 0.72 * k),
                    t.canvas.withValues(alpha: 0.42 + 0.46 * k),
                    t.canvas.withValues(alpha: 0.86 + 0.08 * k),
                    t.canvas.withValues(alpha: 0.95),
                  ])));
                },
              ),
            ),
          )
        else
        // 画面比内容走得慢一点，往下拉时会被拉长
        AnimatedBuilder(
          animation: scroll,
          builder: (_, child) {
            final o = _off;
            return Positioned(top: o > 0 ? -o * 0.45 : 0, left: 0, right: 0, height: paneH + (o < 0 ? -o : 0), child: child!);
          },
          child: SceneView(widget.scene, fit: SceneFit.hero, control: widget.control, fade: fade),
        ),
        Positioned.fill(
          child: list(
            EdgeInsets.only(bottom: 40 + pad.bottom + foot + (widget.root ? 76 : 0)),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: heroH),
              child: Align(
                alignment: Alignment.bottomLeft,
                heightFactor: 1,
                child: Padding(padding: EdgeInsets.fromLTRB(R.page + 4, pad.top + 72, R.page + 4, 20), child: _title(t)),
              ),
            ),
          ),
        ),
        // 滚上去以后，顶上压一条深色，标题缩小留在中间
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AnimatedBuilder(
            animation: scroll,
            builder: (_, child) {
              final k = ((_off - heroH + pad.top + 96) / 40).clamp(0.0, 1.0);
              return Stack(children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: k,
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.62, 1], colors: [t.canvas, t.canvas.withValues(alpha: 0.92), t.canvas.withValues(alpha: 0)]))),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(14, pad.top + 6, 14, 22),
                  child: Row(children: [
                    back ?? const SizedBox(width: 44, height: 44),
                    Expanded(
                      child: IgnorePointer(
                        child: ExcludeSemantics(
                          child: Opacity(opacity: k, child: Text(k == 0 ? '' : widget.title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.headline.copyWith(color: t.ink))),
                        ),
                      ),
                    ),
                    if (widget.actions.isEmpty) const SizedBox(width: 44) else Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: widget.actions),
                  ]),
                ),
              ]);
            },
          ),
        ),
        if (widget.bottom != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.4], colors: [t.canvas.withValues(alpha: 0), t.canvas])),
              child: Padding(padding: EdgeInsets.fromLTRB(R.page, 26, R.page, 14 + pad.bottom), child: widget.bottom),
            ),
          ),
      ]),
    );
  }
}
