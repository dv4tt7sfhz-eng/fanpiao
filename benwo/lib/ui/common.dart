// 主题和几个常用小部件。风格：高级 Apple 质感——暖白画布、磨砂玻璃卡片、橙色立体胶囊按钮、
// iOS 式页面切换（每个页面自带画布和景深）。具体数值在 kit/tokens.dart。
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import 'kit/kit.dart';

export 'kit/kit.dart';

/// 页面切换：iOS 的左右滑（也能从左边缘右滑返回），每个页面都铺上自己的画布
class CanvasTransitions extends PageTransitionsBuilder {
  const CanvasTransitions();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      const CupertinoPageTransitionsBuilder().buildTransitions(route, context, animation, secondaryAnimation, AppCanvas(child: child));
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final t = dark ? Bw.darkSet : Bw.light;
  final scheme = ColorScheme.fromSeed(seedColor: kRed, brightness: b).copyWith(
    primary: kRed,
    onPrimary: kOnAccent,
    secondary: kGlow,
    secondaryContainer: dark ? const Color(0xFF1E232B) : const Color(0xFFE6EAEF),
    onSecondaryContainer: dark ? const Color(0xFFDDE3EA) : const Color(0xFF2B3138),
    surface: t.canvasTop,
    onSurface: t.ink,
    onSurfaceVariant: t.ink2,
    outline: dark ? const Color(0x33FFFFFF) : const Color(0x26301A10),
    outlineVariant: t.hairline,
    surfaceContainerLowest: t.canvasTop,
    surfaceContainerLow: t.canvasTop,
    surfaceContainer: t.canvasTop,
    surfaceContainerHigh: t.canvasTop,
    surfaceContainerHighest: dark ? const Color(0xFF1B1E24) : const Color(0xFFE9ECF0),
  );
  const pill = StadiumBorder();
  final field = OutlineInputBorder(borderRadius: BorderRadius.circular(R.field), borderSide: BorderSide.none);
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    extensions: [t],
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: t.canvasTop,
    splashFactory: NoSplash.splashFactory,
    highlightColor: kRed.withValues(alpha: 0.06),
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
      labelLarge: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFamilyFallback: kFontFallback),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      foregroundColor: t.ink,
      titleTextStyle: Tx.headline.copyWith(color: t.ink),
      iconTheme: IconThemeData(color: t.ink),
      actionsIconTheme: const IconThemeData(color: kRed),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: kRed, foregroundColor: kOnAccent, elevation: 0, shape: StadiumBorder()),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: pill,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.2, fontFamilyFallback: kFontFallback),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 22),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: pill,
        foregroundColor: kRed,
        backgroundColor: t.chip,
        side: BorderSide(color: dark ? const Color(0x33FFFFFF) : Colors.white, width: 1),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, fontFamilyFallback: kFontFallback),
        padding: const EdgeInsets.symmetric(horizontal: 20),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: kRed, textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFamilyFallback: kFontFallback), shape: pill),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: t.ink)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0x14FFFFFF) : const Color(0xB3FFFFFF),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: field,
      enabledBorder: field,
      disabledBorder: field,
      focusedBorder: field.copyWith(borderSide: const BorderSide(color: kRed, width: 1.4)),
      hintStyle: TextStyle(color: t.ink3, fontFamilyFallback: kFontFallback),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      thumbIcon: const WidgetStatePropertyAll(Icon(Icons.circle, color: Colors.transparent)),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kGood : (dark ? const Color(0x33FFFFFF) : const Color(0x22301A10))),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: t.chip,
        selectedBackgroundColor: kRed.withValues(alpha: dark ? 0.3 : 0.14),
        selectedForegroundColor: kRed,
        side: BorderSide(color: dark ? const Color(0x22FFFFFF) : Colors.white),
        shape: pill,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: StadiumBorder(side: BorderSide(color: dark ? const Color(0x22FFFFFF) : Colors.white)),
      backgroundColor: t.chip,
      selectedColor: kRed.withValues(alpha: dark ? 0.3 : 0.14),
      labelStyle: TextStyle(color: t.ink, fontSize: 14, fontWeight: FontWeight.w500, fontFamilyFallback: kFontFallback),
      side: BorderSide(color: dark ? const Color(0x22FFFFFF) : Colors.white),
      checkmarkColor: kRed,
    ),
    cardTheme: CardThemeData(color: t.glassTop, elevation: 0, shape: squircle(R.card), margin: EdgeInsets.zero),
    listTileTheme: ListTileThemeData(
      iconColor: t.ink2,
      titleTextStyle: Tx.headline.copyWith(color: t.ink, fontWeight: FontWeight.w500),
      subtitleTextStyle: Tx.footnote.copyWith(color: t.ink2),
    ),
    dividerTheme: DividerThemeData(color: t.hairline, thickness: 0.6, space: 1),
    dialogTheme: DialogThemeData(backgroundColor: t.canvasTop, surfaceTintColor: Colors.transparent, shape: squircle(28)),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.canvasTop,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xF22A201C) : const Color(0xF21D1714),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4, fontFamilyFallback: kFontFallback),
      shape: squircle(18),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: kRed, linearTrackColor: t.fill, circularTrackColor: t.fill),
    sliderTheme: SliderThemeData(activeTrackColor: kRed, inactiveTrackColor: t.fill, thumbColor: Colors.white, overlayColor: kRed.withValues(alpha: 0.1)),
    checkboxTheme: CheckboxThemeData(shape: const CircleBorder(), side: BorderSide(color: t.ink3, width: 1.5)),
    radioTheme: const RadioThemeData(fillColor: WidgetStatePropertyAll(kRed)),
    tooltipTheme: TooltipThemeData(
      decoration: ShapeDecoration(color: dark ? const Color(0xF22A201C) : const Color(0xF21D1714), shape: squircle(12)),
      textStyle: const TextStyle(color: Colors.white, fontSize: 13, fontFamilyFallback: kFontFallback),
    ),
  );
}

/// 次要的面（输入框旁边、进度条底、小块高亮）
Color cardColor(BuildContext c) => Bw.of(c).dark ? const Color(0x14FFFFFF) : const Color(0xB3FFFFFF);

/// 卡片：现在是磨砂玻璃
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

/// 一行横条：标签 + 圆头渐变条 + 数字
class BarRow extends StatelessWidget {
  final String label, value;
  final double ratio;
  final Color color;
  const BarRow({super.key, required this.label, required this.ratio, required this.value, this.color = kRed});
  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final r = ratio.isNaN ? 0.0 : ratio.clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SizedBox(width: 72, child: Text(label, style: TextStyle(fontSize: 14, color: t.ink, fontFamilyFallback: kFontFallback))),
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
                  gradient: LinearGradient(colors: [Color.lerp(color, Colors.white, 0.3)!, color]),
                  shadows: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 6, offset: const Offset(0, 2))],
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: 64, child: Text(value, textAlign: TextAlign.end, style: TextStyle(fontSize: 14, color: t.ink2, fontFeatures: const [FontFeature.tabularFigures()]))),
      ]),
    );
  }
}

void toast(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 4)));
}
