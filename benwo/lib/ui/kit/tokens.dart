// 设计系统的「数值」：颜色、圆角、字号、动效。所有页面从这里取，改一处全 App 跟着变。
// 风格：只有深色——石墨底、钛灰卡片、冰白文字，银色做强调。
import 'package:material_ui/material_ui.dart';

const kAccent = Color(0xFFDFF1FB); // 强调色：冰银（文字、图标、选中）
const kGood = Color(0xFFC6CBD1); // 完成、营养
const kNeutral = Color(0xFF6B7178);
const kDanger = Color(0xFFFF8A7A); // 只给删除这类收不回来的操作和出错提示
const kOnAccent = Color(0xFF0D0F11); // 银色底上的字
const kSilver = [Color(0xFFF4F6F8), Color(0xFFBFC5CB)]; // 主按钮的银色渐变（钛金属贴图读出来之前先用它）

/// 一套颜色，挂在 Theme 上：Bw.of(context)
@immutable
class Bw extends ThemeExtension<Bw> {
  final Color canvas; // 页面底色
  final Color card, border; // 卡片和 1px 描边
  final Color ink, ink2, ink3; // 文字：主要 / 次要 / 更淡
  final Color hairline; // 分隔线
  final Color fill; // 输入框、进度条底色这类「凹进去」的面
  final Color chip; // 小胶囊的底

  const Bw({
    required this.canvas,
    required this.card,
    required this.border,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.hairline,
    required this.fill,
    required this.chip,
  });

  static const darkSet = Bw(
    canvas: Color(0xFF0B0C0E),
    card: Color(0xFF15171A),
    border: Color(0xFF2B2E33),
    ink: Color(0xFFF1F3F5),
    ink2: Color(0xFFAEB4BC),
    ink3: Color(0xFF7C828A),
    hairline: Color(0x1FFFFFFF),
    fill: Color(0xFF23262B),
    chip: Color(0xFF1F2226),
  );

  static Bw of(BuildContext c) => Theme.of(c).extension<Bw>() ?? darkSet;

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
  static const section = 34.0; // 两段之间
  static const wide = 860.0; // 比这宽就用电脑、平板的排法
  static const column = 660.0; // 宽屏上文字一栏最宽
}

bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width >= R.wide;

/// 中文字体：优先简体（苹果的苹方、安卓的思源黑体），避免有的手机把汉字显示成日文字形
const kFontFallback = ['PingFang SC', 'Microsoft YaHei UI', 'Microsoft YaHei', 'Noto Sans CJK SC', 'Noto Sans SC', 'NotoSansSC', 'Source Han Sans SC', 'sans-serif'];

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
