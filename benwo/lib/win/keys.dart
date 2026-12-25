// 电脑上只用键盘也能按换路页的按钮：Tab、方向键选，回车按下。选中时描一圈白。
import 'package:material_ui/material_ui.dart';

class Reachable extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;
  const Reachable(this.onTap, {super.key, required this.child});
  @override
  State<Reachable> createState() => _ReachableState();
}

class _ReachableState extends State<Reachable> {
  bool on = false;
  @override
  Widget build(BuildContext context) => FocusableActionDetector(
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            widget.onTap();
            return null;
          }),
        },
        onShowFocusHighlight: (v) => setState(() => on = v),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(shape: StadiumBorder(side: on ? const BorderSide(color: Color(0xE6FFFFFF), width: 2) : BorderSide.none)),
          child: widget.child,
        ),
      );
}
