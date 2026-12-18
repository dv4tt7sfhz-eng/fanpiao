// 页面骨架：暖白画布（带柔和光晕和景深）、苹果式大标题页面、分组列表、悬浮玻璃标签栏。
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'depth.dart';
import 'liquid.dart';
import 'glass.dart';
import 'tokens.dart';

/// 给一页套上它的苹果系统色：小标签、选中的胶囊、进度条、单选、文字按钮都跟着变
class Tinted extends StatelessWidget {
  final Color color;
  final Widget child;
  const Tinted({super.key, required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    final th = Theme.of(context);
    final dark = th.brightness == Brightness.dark;
    return PageTint(
      color: color,
      child: Theme(
        data: th.copyWith(
          colorScheme: th.colorScheme.copyWith(primary: color, onPrimary: Colors.white, secondary: color),
          chipTheme: th.chipTheme.copyWith(selectedColor: color.withValues(alpha: dark ? 0.3 : 0.16), checkmarkColor: color),
          progressIndicatorTheme: th.progressIndicatorTheme.copyWith(color: color),
          sliderTheme: th.sliderTheme.copyWith(activeTrackColor: color, overlayColor: color.withValues(alpha: 0.1)),
          radioTheme: RadioThemeData(fillColor: WidgetStatePropertyAll(color)),
          textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: color)),
          textSelectionTheme: th.textSelectionTheme.copyWith(cursorColor: color),
          // 2.9.3：右下角「添加」按钮也用这一页的颜色（黄、薄荷这类亮色配黑字）
          floatingActionButtonTheme: th.floatingActionButtonTheme.copyWith(
              backgroundColor: color, foregroundColor: color.computeLuminance() > 0.55 ? Colors.black : Colors.white),
        ),
        child: child,
      ),
    );
  }
}

/// 画布：上下渐变的暖白底 + 角落里几团很虚的光晕（GPT 渲染的背景图；没到时代码画）。手机一歪，背景慢慢挪。
class AppCanvas extends StatelessWidget {
  final Widget child;
  final bool aura;
  const AppCanvas({super.key, required this.child, this.aura = false});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.canvasTop, t.canvasBottom]),
      ),
      child: Stack(fit: StackFit.expand, children: [
        if (aura && !t.dark)
          Positioned.fill(
            child: IgnorePointer(
              child: Parallax(
                depth: 8,
                child: Transform.scale(
                  scale: 1.06,
                  child: Image.asset(
                    t.dark ? scifi('bg_space') : asset3d('bg_light'),
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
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
    void blob(Offset c, double r, Color col, double a) => canvas.drawCircle(
          c,
          r,
          Paint()..shader = ui.Gradient.radial(c, r, [col.withValues(alpha: a), col.withValues(alpha: 0)]),
        );
    final w = size.width, h = size.height;
    final k = dark ? 0.5 : 1.0;
    // 深空：右上一点冷光、左下一点钛银反光，都很淡
    blob(Offset(w * 0.95, h * 0.06), w * 0.75, kGlow, 0.10 * k);
    blob(Offset(w * 0.05, h * 0.42), w * 0.6, kRed, 0.06 * k);
    blob(Offset(w * 0.9, h * 0.78), w * 0.7, kGlow, 0.05 * k);
    blob(Offset(w * 0.2, h * 0.98), w * 0.55, kRed, 0.08 * k);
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
  final String? cover; // 顶部大图（assets/scifi/名字.webp），标题压在图上，图往下渐隐到黑
  final Color accent; // 这一页的苹果系统色（Ac.orange 等）
  const TabPage({super.key, required this.title, this.overline, this.actions = const [], this.hero, required this.children, this.onRefresh, this.cover, this.accent = Ac.blue});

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
      final b = sc.hasClients && sc.offset > (widget.cover == null ? 46 : 250);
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
    final cover = widget.cover;
    Widget header({bool onImage = false}) {
      final shadow = onImage ? const [Shadow(color: Color(0xAA000000), blurRadius: 14)] : null;
      return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.overline != null)
              Text(widget.overline!, style: Tx.footnote.copyWith(color: onImage ? Color.lerp(widget.accent, Colors.white, 0.15) : widget.accent, fontWeight: FontWeight.w600, letterSpacing: 0.6, shadows: shadow)),
            Text(widget.title, style: Tx.largeTitle.copyWith(color: t.ink, shadows: shadow)),
          ]),
        ),
        for (final a in widget.actions) Padding(padding: const EdgeInsets.only(left: 10, bottom: 2), child: a),
      ]);
    }

    Widget list;
    if (cover == null) {
      list = ListView(
        controller: sc,
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: EdgeInsets.fromLTRB(R.page, pad.top + 14, R.page, pad.bottom + 32),
        children: [
          header(),
          if (widget.hero != null) widget.hero!,
          ...widget.children,
        ],
      );
    } else {
      final h = pad.top + 300;
      list = ListView(
        controller: sc,
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: EdgeInsets.only(bottom: pad.bottom + 32),
        children: [
          SizedBox(
            height: h,
            child: Stack(fit: StackFit.expand, children: [
              ClipRect(
                child: Parallax(
                  depth: 6,
                  child: Transform.scale(
                    scale: 1.05,
                    child: Image.asset(cover.contains('/') ? 'assets/$cover.webp' : scifi(cover), fit: BoxFit.cover, alignment: const Alignment(0, -0.55), filterQuality: FilterQuality.medium, gaplessPlayback: true),
                  ),
                ),
              ),
              // 上面压暗一点（状态栏看得清），下面渐隐进画布
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [const Color(0x99000000), const Color(0x00000000), t.canvasTop.withValues(alpha: 0.55), t.canvasTop],
                    stops: const [0, 0.28, 0.72, 1],
                  ),
                ),
              ),
              Positioned(left: R.page, right: R.page, bottom: 4, child: header(onImage: true)),
            ]),
          ),
          for (final w in [?widget.hero, ...widget.children]) Padding(padding: const EdgeInsets.symmetric(horizontal: R.page), child: w),
        ],
      );
    }
    if (widget.onRefresh != null) list = RefreshIndicator.adaptive(onRefresh: widget.onRefresh!, color: widget.accent, child: list);
    return Tinted(color: widget.accent, child: Stack(children: [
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
    ]));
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
                            ? [Colors.white.withValues(alpha: 0.14), Colors.white.withValues(alpha: 0.10)]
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
