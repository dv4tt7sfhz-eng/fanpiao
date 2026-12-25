// 页面骨架：画布、分组列表、段落小标题。
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'lamp.dart';
import 'tokens.dart';

/// 画布：后面有灯球就透明，没有就是黑底
class AppCanvas extends StatelessWidget {
  final Widget child;
  const AppCanvas({super.key, required this.child});

  @override
  Widget build(BuildContext context) => LampStage.of(context) ? child : ColoredBox(color: Bw.of(context).canvas, child: child);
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

/// 苹果「设置」那样的分组列表：一张卡里放几行，行之间细线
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
      padding: EdgeInsets.fromLTRB(leading == null ? 20 : 14, 11, 12, 11),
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
