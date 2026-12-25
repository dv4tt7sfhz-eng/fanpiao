import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'metal.dart';
import 'tokens.dart';

/// 弹窗：一块暗钛板，按钮也是金属的。写法和 AlertDialog 一样，actions 里最后一个是主按钮
class MetalDialog extends StatelessWidget {
  final Widget? title, content;
  final List<Widget> actions;
  final bool scrollable;
  const MetalDialog({super.key, this.title, this.content, this.actions = const [], this.scrollable = true});

  static int _len(Widget w) => w is TextButton && w.child is Text ? ((w.child! as Text).data ?? '').length : 8;

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context), still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // 两个短的并排，长的、多的摞起来，主按钮在最上面
    final row = actions.length == 1 || actions.length == 2 && actions.every((a) => _len(a) <= 5);
    Widget button(Widget a, bool main) => Metal(
          stuff: main ? Stuff.titanium : Stuff.dark,
          child: TextButtonTheme(
            data: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: main ? kOnAccent : t.ink,
                disabledForegroundColor: (main ? kOnAccent : t.ink).withValues(alpha: 0.38),
                minimumSize: const Size.fromHeight(50),
                shape: const StadiumBorder(),
                textStyle: Tx.headline,
              ),
            ),
            child: a,
          ),
        );
    final keys = [for (var i = 0; i < actions.length; i++) button(actions[i], i == actions.length - 1)];
    Widget body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (title != null) DefaultTextStyle.merge(style: Tx.title2.copyWith(color: t.ink), child: title!),
      if (content != null) ...[
        const SizedBox(height: 10),
        DefaultTextStyle.merge(style: Tx.body.copyWith(color: t.ink2), child: content!),
      ],
      const SizedBox(height: 22),
      if (row)
        Row(children: [
          for (var i = 0; i < keys.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: keys[i])],
        ])
      else
        for (var i = keys.length - 1; i >= 0; i--) ...[keys[i], if (i > 0) const SizedBox(height: 10)],
    ]);
    if (scrollable) body = SingleChildScrollView(child: body);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(),
      insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: still ? 1 : 0.94, end: 1),
          duration: M.normal,
          curve: M.curve,
          builder: (_, v, w) => Transform.scale(scale: v, child: w),
          child: Glass(radius: 28, padding: const EdgeInsets.fromLTRB(22, 22, 22, 20), child: body),
        ),
      ),
    );
  }
}
