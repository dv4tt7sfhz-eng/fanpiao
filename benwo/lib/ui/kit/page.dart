// 页面骨架：分组列表、段落小标题、悬浮玻璃标签栏。
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'liquid.dart';
import 'glass.dart';
import 'tokens.dart';

/// 画布：平的石墨黑底
class AppCanvas extends StatelessWidget {
  final Widget child;
  const AppCanvas({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ColoredBox(color: Bw.of(context).canvas, child: child);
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
        Expanded(child: Text(text, style: Tx.footnote.copyWith(color: t.ink2, fontWeight: FontWeight.w600, letterSpacing: 1.2))),
        if (action != null)
          Press(
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
              child: Text(action!, style: Tx.callout.copyWith(color: kAccent, fontWeight: FontWeight.w600)),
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
      if (i > 0) rows.add(Padding(padding: const EdgeInsets.only(left: 18, right: 18), child: Divider(height: 1, thickness: 0.6, color: t.hairline)));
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
        if (leading != null) ...[SizedBox(width: 36, height: 36, child: Center(child: leading)), const SizedBox(width: 12)],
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

/// 悬浮的玻璃标签栏：手机横在底下，宽屏竖在左边。选中的那一格有一块亮面滑过去
class FloatingTabBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final List<TabItem> items;
  final bool vertical;
  const FloatingTabBar({super.key, required this.index, required this.onTap, required this.items, this.vertical = false});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    Widget cell(int i) => Semantics(
          selected: i == index,
          button: true,
          label: items[i].label,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (i != index) HapticFeedback.selectionClick();
                onTap(i);
              },
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(i == index ? items[i].active : items[i].icon, size: 23, color: i == index ? kAccent : t.ink2),
                const SizedBox(height: 3),
                Text(items[i].label,
                    style: TextStyle(fontSize: 11, height: 1.1, fontWeight: i == index ? FontWeight.w700 : FontWeight.w500, color: i == index ? kAccent : t.ink2, fontFamilyFallback: kFontFallback)),
              ]),
            ),
          ),
        );
    const lens = DecoratedBox(
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: Color(0x26FFFFFF), width: 0.8)),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x2EFFFFFF), Color(0x12FFFFFF)]),
      ),
    );
    if (vertical) {
      const h = 66.0;
      return LiquidGlass(
        radius: 34,
        padding: const EdgeInsets.all(5),
        child: SizedBox(
          width: 62,
          height: h * items.length,
          child: Stack(children: [
            AnimatedPositioned(duration: M.normal, curve: M.curve, top: index * h, height: h, left: 0, right: 0, child: lens),
            Column(children: [for (var i = 0; i < items.length; i++) SizedBox(height: h, width: 62, child: cell(i))]),
          ]),
        ),
      );
    }
    final row = SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        LiquidGlass(
          radius: 34,
          padding: const EdgeInsets.all(5),
          child: SizedBox(
            height: 56,
            width: 104.0 * items.length,
            child: Stack(children: [
              AnimatedPositioned(duration: M.normal, curve: M.curve, left: index * 104.0, width: 104, top: 0, bottom: 0, child: lens),
              Row(children: [for (var i = 0; i < items.length; i++) SizedBox(width: 104, child: cell(i))]),
            ]),
          ),
        ),
      ]),
    );
    // 标签栏后面的内容慢慢暗下去，不和它抢
    final ink = t.canvas;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
        left: 0,
        right: 0,
        top: -34,
        bottom: 0,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.42, 1], colors: [ink.withValues(alpha: 0), ink.withValues(alpha: 0.86), ink.withValues(alpha: 0.97)]),
            ),
          ),
        ),
      ),
      row,
    ]);
  }
}
