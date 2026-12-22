// 设计系统的「数值」：颜色、玻璃、阴影、圆角、字号、动效。所有页面从这里取，改一处全 App 跟着变。
// 风格：高级 Apple 质感——暖白画布、磨砂玻璃卡片、柔和的影棚光、立体的 3D 主视觉。
import 'package:material_ui/material_ui.dart';

const kRed = Color(0xFFFF4A1C); // 主色：暖橙红
const kRedLight = Color(0xFFFF7A4D); // 主色渐变的亮端
const kGood = Color(0xFF2E9D5B); // 点缀绿：完成、营养
const kNeutral = Color(0xFF5B6478);
const kCyan = Color(0xFF5BE3FF); // 科技感点缀：数据、发光边

/// 一套颜色和材质（浅色、深色各一套），挂在 Theme 上：Bw.of(context)
@immutable
class Bw extends ThemeExtension<Bw> {
  final bool dark;
  final Color canvasTop, canvasBottom; // 画布上下渐变
  final Color ink, ink2, ink3; // 文字：主要 / 次要 / 更淡
  final Color hairline; // 分隔线
  final Color glassTop, glassBottom; // 玻璃卡片的填充（上亮下暗一点）
  final Color edgeTop, edgeBottom; // 玻璃边缘的高光描边
  final Color shadowFar, shadowNear; // 两层阴影：远处柔、近处实
  final Color fill; // 输入框、进度条底色这类「凹进去」的面
  final Color chip; // 小胶囊的底

  const Bw({
    required this.dark,
    required this.canvasTop,
    required this.canvasBottom,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.hairline,
    required this.glassTop,
    required this.glassBottom,
    required this.edgeTop,
    required this.edgeBottom,
    required this.shadowFar,
    required this.shadowNear,
    required this.fill,
    required this.chip,
  });

  // 浅色：苹果系统分组底色 #F2F2F7 + 纯白卡片；文字是苹果的黑和系统灰
  static const light = Bw(
    dark: false,
    canvasTop: Color(0xFFF2F2F7),
    canvasBottom: Color(0xFFF2F2F7),
    ink: Color(0xFF000000),
    ink2: Color(0xFF8E8E93),
    ink3: Color(0xFFC7C7CC),
    hairline: Color(0x1F3C3C43),
    glassTop: Color(0xFFFFFFFF),
    glassBottom: Color(0xFFFFFFFF),
    edgeTop: Color(0x00FFFFFF),
    edgeBottom: Color(0x00FFFFFF),
    shadowFar: Color(0x0A000000),
    shadowNear: Color(0x05000000),
    fill: Color(0x14787880),
    chip: Color(0x14787880),
  );

  // 科幻深色（现在唯一的样子）：深空黑底 + 半透明玻璃面板 + 冷青色发光描边
  static const darkSet = Bw(
    dark: true,
    canvasTop: Color(0xFF070A12),
    canvasBottom: Color(0xFF020306),
    ink: Color(0xFFF4F7FB),
    ink2: Color(0xFF8C96A8),
    ink3: Color(0xFF4A5263),
    hairline: Color(0x1F9FE8FF),
    glassTop: Color(0x1AB4DCFF),
    glassBottom: Color(0x0A80B4FF),
    edgeTop: Color(0x8C8FE6FF),
    edgeBottom: Color(0x148FE6FF),
    shadowFar: Color(0x2600C8FF),
    shadowNear: Color(0x00000000),
    fill: Color(0x1A9FE8FF),
    chip: Color(0x149FE8FF),
  );

  static Bw of(BuildContext c) => Theme.of(c).extension<Bw>() ?? light;

  List<BoxShadow> get cardShadows => [
        BoxShadow(color: shadowFar, blurRadius: 34, offset: const Offset(0, 16), spreadRadius: -6),
        BoxShadow(color: shadowNear, blurRadius: 8, offset: const Offset(0, 2)),
      ];

  @override
  Bw copyWith() => this;

  @override
  Bw lerp(Bw? other, double t) => t < 0.5 || other == null ? this : other;
}

/// 圆角和间距
class R {
  static const card = 26.0; // 卡片（苹果的连续曲率圆角）
  static const tile = 22.0; // 小方块
  static const field = 16.0; // 输入框
  static const page = 20.0; // 页面左右留白
  static const gap = 12.0; // 卡片之间
  static const section = 30.0; // 两段之间
}

/// 中文字体：优先简体（苹果的苹方、安卓的思源黑体），避免有的手机把汉字显示成日文字形
const kFontFallback = ['PingFang SC', 'Noto Sans CJK SC', 'Noto Sans SC', 'NotoSansSC', 'Source Han Sans SC', 'sans-serif'];

/// 字号：照着苹果的字号层级来（大标题 34、标题 28/22/20、正文 17、脚注 13）
class Tx {
  static const largeTitle = TextStyle(fontSize: 34, height: 1.18, fontWeight: FontWeight.w700, letterSpacing: 0.2, fontFamilyFallback: kFontFallback);
  static const title1 = TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: 0.2, fontFamilyFallback: kFontFallback);
  static const title2 = TextStyle(fontSize: 22, height: 1.25, fontWeight: FontWeight.w700, fontFamilyFallback: kFontFallback);
  static const title3 = TextStyle(fontSize: 19, height: 1.3, fontWeight: FontWeight.w600, fontFamilyFallback: kFontFallback);
  static const headline = TextStyle(fontSize: 17, height: 1.35, fontWeight: FontWeight.w600, fontFamilyFallback: kFontFallback);
  static const body = TextStyle(fontSize: 16, height: 1.5, fontFamilyFallback: kFontFallback);
  static const callout = TextStyle(fontSize: 15, height: 1.45, fontFamilyFallback: kFontFallback);
  static const footnote = TextStyle(fontSize: 13, height: 1.4, fontFamilyFallback: kFontFallback);
  static const caption = TextStyle(fontSize: 12, height: 1.3, fontWeight: FontWeight.w500, fontFamilyFallback: kFontFallback);

  /// 大数字（百分比、计时）：等宽数字，字距收紧一点
  static TextStyle number(double size, {Color? color, FontWeight weight = FontWeight.w700}) => TextStyle(
        fontSize: size,
        height: 1.0,
        fontWeight: weight,
        letterSpacing: -size * 0.03,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontFamilyFallback: kFontFallback,
      );
}

/// 动效：按下缩一点、弹簧回来；进场轻轻上浮
class M {
  static const press = 0.965;
  static const fast = Duration(milliseconds: 180);
  static const normal = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 520);
  static const curve = Cubic(0.2, 0.9, 0.25, 1.0); // 苹果常用的「快出慢停」
  static const spring = SpringDescription(mass: 1, stiffness: 420, damping: 30);
}
