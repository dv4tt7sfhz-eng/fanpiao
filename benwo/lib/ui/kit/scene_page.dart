// 每个功能页的骨架：灯球在上面，标题在它下面，内容接着往下滚，灯球跟着一起走；宽屏时灯球和标题在左边一栏。
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'lamp.dart';
import 'metal.dart';
import 'page.dart';
import 'tokens.dart';

/// 压在画面上的字：加一层很软的暗影，亮的地方也看得清
const kOnScene = [Shadow(color: Color(0x99000000), blurRadius: 22), Shadow(color: Color(0x73000000), blurRadius: 5)];

/// 圆的金属按钮（返回、右上角的操作）
class RoundGlass extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback? onTap;
  const RoundGlass(this.icon, {super.key, required this.tip, this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: Press(onTap: onTap, child: Metal(stuff: Stuff.dark, child: SizedBox(width: 46, height: 46, child: Icon(icon, size: 20, color: Bw.of(context).ink)))),
      );
}

class ScenePage extends StatefulWidget {
  final String title;

  /// 标题下面一句话
  final String? line;
  final List<Widget> children;

  /// 很长的列表：接在 children 后面，滚到哪里造到哪里
  final int? itemCount;
  final IndexedWidgetBuilder? itemBuilder;

  /// 右上角
  final List<Widget> actions;

  /// 标题上面的大东西（计时、数字）
  final Widget? head;

  /// 固定在底下的按钮
  final Widget? bottom;
  final Future<void> Function()? onRefresh;
  final EdgeInsets padding;

  /// 首页下面那三页：不要返回键，底下给底栏留位置
  final bool root;

  /// 宽屏时一栏放不下的换成两栏
  final double column;
  const ScenePage({
    super.key,
    required this.title,
    required this.children,
    this.itemCount,
    this.itemBuilder,
    this.line,
    this.actions = const [],
    this.head,
    this.bottom,
    this.onRefresh,
    this.padding = const EdgeInsets.symmetric(horizontal: R.page),
    this.root = false,
    this.column = R.column,
  });

  @override
  State<ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends State<ScenePage> {
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    scroll.addListener(_moved);
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  double get _off => scroll.hasClients && scroll.positions.length == 1 ? scroll.offset : 0;

  /// 灯球跟着内容一起往上走（宽屏时它在旁边，不用）
  void _moved() {
    if (!mounted || isWide(context) || !LampStage.of(context) || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    Lamp.me.scrolled(_off.clamp(-120.0, 420.0));
  }

  /// 底栏后面的内容慢慢沉进黑里
  Widget _sink(Bw t) => IgnorePointer(
      child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.62], colors: [t.canvas.withValues(alpha: 0), t.canvas]))));

  Widget _title(Bw t, {double size = 32}) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (widget.head != null) ...[widget.head!, const SizedBox(height: 14)],
        Text(widget.title, style: Tx.largeTitle.copyWith(color: t.ink, fontSize: size, shadows: kOnScene)),
        if (widget.line != null && widget.line!.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(widget.line!, style: Tx.body.copyWith(color: t.ink.withValues(alpha: 0.80), shadows: kOnScene))),
      ]);

  @override
  Widget build(BuildContext context) => Roomy(builder: _page);

  Widget _page(BuildContext context) {
    final t = Bw.of(context);
    final size = MediaQuery.sizeOf(context), pad = MediaQuery.paddingOf(context);
    final wide = size.width >= R.wide;
    final canPop = !widget.root && (ModalRoute.of(context)?.canPop ?? false);
    final back = canPop ? RoundGlass(CupertinoIcons.back, tip: '返回', onTap: () => Navigator.of(context).maybePop()) : null;
    final foot = (widget.bottom == null ? 0.0 : 84.0) + (widget.root ? 84 : 0), lamp = LampStage.of(context);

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
      if (widget.onRefresh != null) l = RefreshIndicator(onRefresh: widget.onRefresh!, color: kAccent, edgeOffset: wide ? 40 : pad.top + 96, child: l);
      return l;
    }

    if (wide) {
      final pane = (size.width * 0.40).clamp(340.0, 640.0);
      return LampSpot(
        Spot.page,
        child: Scaffold(
          backgroundColor: lamp ? Colors.transparent : t.canvas,
          body: Stack(children: [
            // 右边放内容的地方，后面的湖压暗
            Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(stops: [(pane * 0.72) / size.width, pane / size.width + 0.06, 1], colors: [t.canvas.withValues(alpha: 0), t.canvas.withValues(alpha: 0.80), t.canvas.withValues(alpha: 0.88)]))))),
            Row(children: [
              SizedBox(
                width: pane,
                child: Stack(fit: StackFit.expand, children: [
                  Positioned(left: 44, right: 28, top: size.height * 0.60, bottom: 0, child: Align(alignment: Alignment.topLeft, child: SingleChildScrollView(child: _title(t, size: 40)))),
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
                  if (widget.root) Positioned(left: 0, right: 0, bottom: 0, height: pad.bottom + 116, child: _sink(t)),
                  if (widget.actions.isNotEmpty) Positioned(right: 28, top: 24 + pad.top, child: Row(spacing: 10, children: widget.actions)),
                  if (widget.bottom != null) ...[
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 118 + pad.bottom,
                      child: IgnorePointer(
                          child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.45], colors: [t.canvas.withValues(alpha: 0), t.canvas])))),
                    ),
                    Positioned(left: 0, right: 0, bottom: 24 + pad.bottom, child: Center(child: SizedBox(width: math.min(widget.column, size.width - pane - 48), child: widget.bottom))),
                  ],
                ]),
              ),
            ]),
          ]),
        ),
      );
    }

    final top = pad.top + 116; // 灯球占的地方
    // 竖着的平板：内容最宽 680，居中
    final side = math.max(0.0, (size.width - 680 - R.page * 2) / 2);
    return LampSpot(
      Spot.page,
      child: Scaffold(
        backgroundColor: lamp ? Colors.transparent : t.canvas,
        body: Stack(children: [
          Positioned.fill(
            child: list(
              EdgeInsets.fromLTRB(side, 0, side, 40 + pad.bottom + foot),
              Padding(padding: EdgeInsets.fromLTRB(R.page + 4, top, R.page + 4, 18), child: _title(t)),
            ),
          ),
          // 滚上去以后，顶上压一条黑，标题缩小留在中间
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedBuilder(
              animation: scroll,
              builder: (_, child) {
                final k = ((_off - 78) / 40).clamp(0.0, 1.0);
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
                    padding: EdgeInsets.fromLTRB(14, pad.top + 12, 14, 22),
                    child: Row(children: [
                      back ?? const SizedBox(width: 46, height: 46),
                      Expanded(
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: Opacity(opacity: k, child: Text(k == 0 ? '' : widget.title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.headline.copyWith(color: t.ink))),
                          ),
                        ),
                      ),
                      if (widget.actions.isEmpty) const SizedBox(width: 46) else Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: widget.actions),
                    ]),
                  ),
                ]);
              },
            ),
          ),
          if (widget.root)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: pad.bottom + 116,
              child: _sink(t),
            ),
          if (widget.bottom != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.4], colors: [t.canvas.withValues(alpha: 0), t.canvas])),
                child: Padding(padding: EdgeInsets.fromLTRB(R.page + side, 26, R.page + side, 14 + pad.bottom), child: widget.bottom),
              ),
            ),
        ]),
      ),
    );
  }
}
