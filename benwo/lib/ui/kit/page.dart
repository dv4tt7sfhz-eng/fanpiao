// 页面骨架：暖白画布（带柔和光晕和景深）、苹果式大标题页面、分组列表、悬浮玻璃标签栏。
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'depth.dart';
import 'liquid.dart';
import 'glass.dart';
import 'tokens.dart';

/// 画布：上下渐变的暖白底 + 角落里几团很虚的光晕（GPT 渲染的背景图；没到时代码画）。手机一歪，背景慢慢挪。
class AppCanvas extends StatelessWidget {
  final Widget child;
  final bool aura;
  const AppCanvas({super.key, required this.child, this.aura = true});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.canvasTop, t.canvasBottom]),
      ),
      child: Stack(fit: StackFit.expand, children: [
        if (aura)
          Positioned.fill(
            child: IgnorePointer(
              child: Parallax(
                depth: 8,
                child: Transform.scale(
                  scale: 1.06,
                  child: Image.asset(
                    asset3d('bg_scifi_none'),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => _CodeAura(dark: t.dark),
                  ),
                ),
              ),
            ),
          ),
        BackdropGroup(child: child),
      ]),
    );
  }
}

class _CodeAura extends StatelessWidget {
  final bool dark;
  const _CodeAura({required this.dark});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _AuraPainter(dark));
}

class _AuraPainter extends CustomPainter {
  final bool dark;
  _AuraPainter(this.dark);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    void glow(Offset c, double r, Color col, double a) => canvas.drawCircle(
          c, r, Paint()..shader = ui.Gradient.radial(c, r, [col.withValues(alpha: a), col.withValues(alpha: 0)]));
    // 远处的星云光
    glow(Offset(w * 0.9, h * 0.04), w * 0.8, kCyan, 0.13);
    glow(Offset(w * 0.0, h * 0.5), w * 0.7, const Color(0xFF6A5BFF), 0.10);
    glow(Offset(w * 0.85, h * 0.95), w * 0.7, kRed, 0.10);
    // 透视网格（像 HUD 的地面）
    final grid = Paint()..strokeWidth = 0.6;
    const step = 28.0;
    for (var x = 0.0; x < w; x += step) {
      grid.color = kCyan.withValues(alpha: 0.035);
      canvas.drawLine(Offset(x, 0), Offset(x, h), grid);
    }
    for (var y = 0.0; y < h; y += step) {
      grid.color = kCyan.withValues(alpha: 0.035);
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
    }
    // 星点
    final r = math.Random(7);
    final dot = Paint();
    for (var i = 0; i < 70; i++) {
      dot.color = Colors.white.withValues(alpha: 0.15 + r.nextDouble() * 0.45);
      canvas.drawCircle(Offset(r.nextDouble() * w, r.nextDouble() * h), r.nextDouble() * 0.9 + 0.2, dot);
    }
  }

  @override
  bool shouldRepaint(_AuraPainter old) => old.dark != dark;
}

/// 主页面（今天 / 计划 / 守护 / 成长 / 报告）：苹果式大标题；往下滑时顶上出现一条玻璃小标题栏。
class TabPage extends StatefulWidget {
  final String title;
  final String? overline; // 大标题上面一行小字（日期、状态）
  final List<Widget> actions;
  final Widget? hero;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  const TabPage({super.key, required this.title, this.overline, this.actions = const [], this.hero, required this.children, this.onRefresh});

  @override
  State<TabPage> createState() => _TabPageState();
}

class _TabPageState extends State<TabPage> {
  final sc = ScrollController();
  bool bar = false;

  @override
  void initState() {
    super.initState();
    sc.addListener(() {
      final b = sc.hasClients && sc.offset > 46;
      if (b != bar) setState(() => bar = b);
    });
  }

  @override
  void dispose() {
    sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final pad = MediaQuery.paddingOf(context);
    Widget list = ListView(
      controller: sc,
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: EdgeInsets.fromLTRB(R.page, pad.top + 14, R.page, pad.bottom + 32),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (widget.overline != null)
                Text(widget.overline!, style: Tx.footnote.copyWith(color: t.ink2, fontWeight: FontWeight.w600, letterSpacing: 0.3)),
              Text(widget.title, style: Tx.largeTitle.copyWith(color: t.ink)),
            ]),
          ),
          for (final a in widget.actions) Padding(padding: const EdgeInsets.only(left: 10, bottom: 2), child: a),
        ]),
        if (widget.hero != null) widget.hero!,
        ...widget.children,
      ],
    );
    if (widget.onRefresh != null) list = RefreshIndicator.adaptive(onRefresh: widget.onRefresh!, color: kRed, child: list);
    return Stack(children: [
      list,
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: IgnorePointer(
          // 只是一行标题，不挡住下面的按钮
          child: AnimatedOpacity(
            opacity: bar ? 1 : 0,
            duration: M.fast,
            child: ClipRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  height: pad.top + 46,
                  alignment: Alignment.bottomCenter,
                  padding: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: t.canvasTop.withValues(alpha: 0.72),
                    border: Border(bottom: BorderSide(color: t.hairline)),
                  ),
                  child: Text(widget.title, style: Tx.headline.copyWith(color: t.ink)),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// 一段的小标题（右边可以放一个文字按钮）
class SectionLabel extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final double top;
  const SectionLabel(this.text, {super.key, this.action, this.onAction, this.top = R.section});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 10, left: 4, right: 2),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Text(text, style: Tx.title3.copyWith(color: t.ink, fontWeight: FontWeight.w700))),
        if (action != null)
          Press(
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
              child: Text(action!, style: Tx.callout.copyWith(color: kRed, fontWeight: FontWeight.w600)),
            ),
          ),
      ]),
    );
  }
}

/// 苹果「设置」那样的分组列表：一张玻璃卡里放几行，行之间细线
class GroupList extends StatelessWidget {
  final List<Widget> children;
  const GroupList({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(Padding(padding: const EdgeInsets.only(left: 64), child: Divider(height: 1, thickness: 0.6, color: t.hairline)));
      rows.add(children[i]);
    }
    return Glass(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: rows));
  }
}

class GroupRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final String? value;
  final VoidCallback? onTap;
  final bool chevron;
  const GroupRow({super.key, this.leading, required this.title, this.subtitle, this.trailing, this.value, this.onTap, this.chevron = true});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    Widget row = Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      child: Row(children: [
        if (leading != null) ...[SizedBox(width: 38, height: 38, child: Center(child: leading)), const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Tx.headline.copyWith(color: t.ink, fontWeight: FontWeight.w500)),
            if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, style: Tx.footnote.copyWith(color: t.ink2)),
          ]),
        ),
        if (value != null) Padding(padding: const EdgeInsets.only(left: 8), child: Text(value!, style: Tx.callout.copyWith(color: t.ink2))),
        ?trailing,
        if (onTap != null && chevron && trailing == null) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.chevron_right_rounded, color: t.ink3)),
      ]),
    );
    if (onTap != null) row = Press(onTap: onTap, scale: 0.985, child: row);
    return row;
  }
}

class TabItem {
  final String label;
  final IconData icon, active;
  const TabItem(this.label, this.icon, this.active);
}

/// 悬浮的玻璃标签栏（像 iOS 26）：选中的那一格有一块玻璃「镜片」弹过去
class FloatingTabBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final List<TabItem> items;
  const FloatingTabBar({super.key, required this.index, required this.onTap, required this.items});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: LiquidGlass(
          radius: 34,
          padding: const EdgeInsets.all(5),
          child: SizedBox(
            height: 58,
            child: LayoutBuilder(builder: (context, box) {
              final w = box.maxWidth / items.length;
              return Stack(children: [
                AnimatedPositioned(
                  duration: M.normal,
                  curve: M.curve,
                  left: index * w,
                  width: w,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: const StadiumBorder(),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: t.dark
                            ? [kCyan.withValues(alpha: 0.22), kCyan.withValues(alpha: 0.08)]
                            : [const Color(0x1F787880), const Color(0x1F787880)],
                      ),
                    ),
                  ),
                ),
                Row(children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == index,
                        button: true,
                        label: items[i].label,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (i != index) HapticFeedback.selectionClick();
                            onTap(i);
                          },
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(i == index ? items[i].active : items[i].icon, size: 23, color: i == index ? kRed : t.ink2),
                            const SizedBox(height: 3),
                            Text(items[i].label,
                                style: TextStyle(fontSize: 11, height: 1.1, fontWeight: i == index ? FontWeight.w700 : FontWeight.w500, color: i == index ? kRed : t.ink2)),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}

/// 慢慢浮现 + 往上挪一点（进场动画），delay 用来让一排卡片一张张出来
class Reveal extends StatefulWidget {
  final Widget child;
  final int index;
  const Reveal({super.key, required this.child, this.index = 0});
  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: M.slow);

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 40 * widget.index.clamp(0, 8)), () {
      if (mounted) c.forward();
    });
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return widget.child;
    final a = CurvedAnimation(parent: c, curve: M.curve);
    return FadeTransition(
      opacity: a,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) => Transform.translate(offset: Offset(0, (1 - a.value) * 14), child: child),
        child: widget.child,
      ),
    );
  }
}
