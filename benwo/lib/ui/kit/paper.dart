// 镜头推到纸占满屏幕以后：深色的字直接印在纸上，没有卡片。
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'tokens.dart';

const kPaperInk = Color(0xFF1A1C1F);

/// 纸上的版心
class PaperFill extends StatelessWidget {
  final Widget child;
  const PaperFill({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context), size = MediaQuery.sizeOf(context), keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Padding(padding: EdgeInsets.fromLTRB(30, pad.top + (size.width >= R.wide ? 64 : 28), 30, math.max(pad.bottom + 26, keyboard + 14)), child: child),
      ),
    );
  }
}

/// 纸上的按钮：墨色
class InkButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final bool solid;
  const InkButton(this.text, this.onTap, {super.key, this.solid = true});
  @override
  Widget build(BuildContext context) => Press(
        onTap: onTap,
        child: DecoratedBox(
          decoration: ShapeDecoration(color: solid ? kPaperInk : const Color(0x141A1C1F), shape: StadiumBorder(side: BorderSide(color: solid ? kPaperInk : const Color(0x661A1C1F)))),
          child: SizedBox(height: 54, child: Center(child: Text(text, style: Tx.headline.copyWith(color: solid ? const Color(0xFFEEF0F2) : kPaperInk)))),
        ),
      );
}

/// 没有框的输入框：直接写在金属或者纸上
InputDecoration bareField(String hint, {Color? color}) => InputDecoration(
      filled: false,
      isCollapsed: true,
      contentPadding: EdgeInsets.zero,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      hintText: hint,
      hintStyle: TextStyle(color: color ?? const Color(0x991A1C1F), fontFamilyFallback: kFontFallback),
    );
