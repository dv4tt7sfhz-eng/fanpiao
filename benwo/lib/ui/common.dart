// 主题和几个常用小部件。风格：石墨黑底、钛灰卡片、冰白文字、银色按钮，iOS 式页面切换。
// 具体数值在 kit/tokens.dart。
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import 'kit/kit.dart';

export 'kit/kit.dart';

/// 页面切换：苹果保留左右滑（能从左边缘右滑返回）；安卓和电脑是镜头往前走。每个页面都铺上自己的画布
class CanvasTransitions extends PageTransitionsBuilder {
  const CanvasTransitions();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      Theme.of(context).platform == TargetPlatform.iOS
          ? const CupertinoPageTransitionsBuilder().buildTransitions(route, context, animation, secondaryAnimation, AppCanvas(child: child))
          : DepthTransition(from: animation, over: secondaryAnimation, child: AppCanvas(child: child));
}

ThemeData buildTheme(Brightness ignored) {
  // 只有深色一套（参数保留，main.dart 和测试都这样调用）
  const b = Brightness.dark;
  const t = Bw.darkSet;
  final scheme = ColorScheme.fromSeed(seedColor: kAccent, brightness: b).copyWith(
    primary: kAccent,
    onPrimary: kOnAccent,
    secondary: kGood,
    onSecondary: kOnAccent,
    secondaryContainer: t.fill,
    onSecondaryContainer: kAccent,
    error: kDanger,
    surface: t.canvas,
    onSurface: t.ink,
    onSurfaceVariant: t.ink2,
    outline: t.border,
    outlineVariant: t.hairline,
    surfaceContainerLowest: t.canvas,
    surfaceContainerLow: t.card,
    surfaceContainer: t.card,
    surfaceContainerHigh: t.card,
    surfaceContainerHighest: t.fill,
  );
  const pill = StadiumBorder();
  final field = OutlineInputBorder(borderRadius: BorderRadius.circular(R.field), borderSide: BorderSide(color: t.border));
  const label = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, fontFamilyFallback: kFontFallback);
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    extensions: const [t],
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: t.canvas,
    splashFactory: NoSplash.splashFactory,
    highlightColor: kAccent.withValues(alpha: 0.06),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CanvasTransitions(),
      TargetPlatform.iOS: CanvasTransitions(),
      TargetPlatform.fuchsia: CanvasTransitions(),
      TargetPlatform.linux: CanvasTransitions(),
      TargetPlatform.macOS: CanvasTransitions(),
      TargetPlatform.windows: CanvasTransitions(),
    }),
    textTheme: TextTheme(
      headlineLarge: Tx.title1.copyWith(color: t.ink),
      headlineMedium: Tx.title1.copyWith(color: t.ink, fontSize: 26),
      headlineSmall: Tx.title2.copyWith(color: t.ink),
      titleLarge: Tx.title3.copyWith(color: t.ink, fontWeight: FontWeight.w700),
      titleMedium: Tx.headline.copyWith(color: t.ink),
      titleSmall: Tx.callout.copyWith(color: t.ink, fontWeight: FontWeight.w600),
      bodyLarge: Tx.body.copyWith(color: t.ink),
      bodyMedium: Tx.callout.copyWith(color: t.ink),
      bodySmall: Tx.footnote.copyWith(color: t.ink2),
      labelLarge: label,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: t.canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      foregroundColor: t.ink,
      titleTextStyle: Tx.headline.copyWith(color: t.ink),
      iconTheme: IconThemeData(color: t.ink),
      actionsIconTheme: const IconThemeData(color: kAccent),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFE9ECEF), foregroundColor: kOnAccent, minimumSize: const Size(64, 50), shape: pill, textStyle: label, elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 22)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50), shape: const SlabBorder(40), side: BorderSide.none, foregroundColor: t.ink, backgroundColor: t.chip, textStyle: label, padding: const EdgeInsets.symmetric(horizontal: 20)),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: kAccent, textStyle: label.copyWith(fontSize: 15), shape: pill)),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: Color(0xFFE9ECEF), foregroundColor: kOnAccent),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: t.ink)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: t.card,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: field,
      enabledBorder: field,
      disabledBorder: field,
      focusedBorder: field.copyWith(borderSide: const BorderSide(color: kAccent, width: 1.4)),
      hintStyle: TextStyle(color: t.ink3, fontFamilyFallback: kFontFallback),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kOnAccent : t.ink2),
      thumbIcon: const WidgetStatePropertyAll(Icon(Icons.circle, color: Colors.transparent)),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kAccent : t.fill),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(backgroundColor: t.chip, selectedBackgroundColor: kAccent, selectedForegroundColor: kOnAccent, side: BorderSide(color: t.border), shape: pill),
    ),
    chipTheme: ChipThemeData(
      shape: StadiumBorder(side: BorderSide(color: t.border)),
      backgroundColor: t.chip,
      selectedColor: kAccent.withValues(alpha: 0.2),
      labelStyle: TextStyle(color: t.ink, fontSize: 14, fontWeight: FontWeight.w500, fontFamilyFallback: kFontFallback),
      side: WidgetStateBorderSide.resolveWith((s) => BorderSide(color: s.contains(WidgetState.selected) ? kAccent : t.border)),
      checkmarkColor: kAccent,
    ),
    cardTheme: CardThemeData(color: t.card, elevation: 0, shape: squircle(R.card), margin: EdgeInsets.zero),
    listTileTheme: ListTileThemeData(
      iconColor: t.ink2,
      titleTextStyle: Tx.headline.copyWith(color: t.ink, fontWeight: FontWeight.w500),
      subtitleTextStyle: Tx.footnote.copyWith(color: t.ink2),
    ),
    dividerTheme: DividerThemeData(color: t.hairline, thickness: 0.6, space: 1),
    dialogTheme: DialogThemeData(backgroundColor: t.card, surfaceTintColor: Colors.transparent, shape: const SlabBorder(28)),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: t.fill,
      contentTextStyle: TextStyle(color: t.ink, fontSize: 15, height: 1.4, fontFamilyFallback: kFontFallback),
      shape: const SlabBorder(18),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: kAccent, linearTrackColor: t.fill, circularTrackColor: t.fill),
    sliderTheme: SliderThemeData(activeTrackColor: kAccent, inactiveTrackColor: t.fill, thumbColor: Colors.white, overlayColor: kAccent.withValues(alpha: 0.1)),
    checkboxTheme: CheckboxThemeData(shape: const CircleBorder(), side: BorderSide(color: t.ink3, width: 1.5)),
    radioTheme: const RadioThemeData(fillColor: WidgetStatePropertyAll(kAccent)),
    tooltipTheme: TooltipThemeData(
      decoration: ShapeDecoration(color: t.fill, shape: const SlabBorder(12)),
      textStyle: TextStyle(color: t.ink, fontSize: 13, fontFamilyFallback: kFontFallback),
    ),
  );
}

/// 次要的面（输入框旁边、进度条底、小块高亮）
Color cardColor(BuildContext c) => Bw.of(c).card;

/// 卡片
class Box extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? tint;
  final VoidCallback? onTap;
  const Box({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.tint, this.onTap});
  @override
  Widget build(BuildContext context) => Glass(padding: padding, tint: tint, onTap: onTap, child: child);
}

/// 一段的标题
class H2 extends StatelessWidget {
  final String text;
  const H2(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 10, left: 4),
        child: Text(text, style: Tx.title3.copyWith(fontWeight: FontWeight.w700, color: Bw.of(context).ink)),
      );
}

class Muted extends StatelessWidget {
  final String text;
  const Muted(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(text, style: Tx.callout.copyWith(color: Bw.of(context).ink2, fontSize: 14));
}

/// 卡片外面单独一段说明：和小标题、页面标题对齐
class Hint extends StatelessWidget {
  final String text;
  const Hint(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Muted(text));
}

/// 展开看细节：页面上只留一句话，想知道的人点开
class More extends StatefulWidget {
  final String detail, label;
  const More(this.detail, {super.key, this.label = '了解更多'});
  @override
  State<More> createState() => _MoreState();
}

class _MoreState extends State<More> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Press(
        onTap: () => setState(() => open = !open),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: Text(open ? '收起' : widget.label, style: Tx.footnote.copyWith(color: t.ink, fontWeight: FontWeight.w600))),
            const SizedBox(width: 2),
            Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18, color: t.ink2),
          ]),
        ),
      ),
      AnimatedSize(
        duration: M.normal,
        curve: M.curve,
        alignment: Alignment.topLeft,
        child: open ? Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(widget.detail, style: Tx.footnote.copyWith(color: t.ink2, height: 1.6))) : const SizedBox(width: double.infinity),
      ),
    ]);
  }
}

double barLabelWidth(BuildContext c) => MediaQuery.textScalerOf(c).scale(80);

/// 一行横条：标签 + 圆头渐变条 + 数字
class BarRow extends StatelessWidget {
  final String label, value;
  final double ratio;
  final Color color;
  const BarRow({super.key, required this.label, required this.ratio, required this.value, this.color = kAccent});
  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final r = ratio.isNaN ? 0.0 : ratio.clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        // 两头的字各占一行：宽度跟着字号走
        SizedBox(width: barLabelWidth(context), child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: t.ink, fontFamilyFallback: kFontFallback))),
        Expanded(
          child: Container(
            height: 12,
            decoration: ShapeDecoration(shape: const StadiumBorder(), color: t.fill),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              heightFactor: 1,
              widthFactor: r < 0.04 && r > 0 ? 0.04 : r,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  color: color,
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: barLabelWidth(context),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(value, maxLines: 1, style: TextStyle(fontSize: 14, color: t.ink2, fontFeatures: const [FontFeature.tabularFigures()])),
          ),
        ),
      ]),
    );
  }
}

void toast(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 4)));
}
