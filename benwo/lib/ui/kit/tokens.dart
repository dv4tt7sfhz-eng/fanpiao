// 设计系统的「数值」：颜色、玻璃、阴影、圆角、字号、动效。所有页面从这里取，改一处全 App 跟着变。
// 风格（2.7 科幻钛银）：深空黑画布、深色玻璃卡片 + 极细银色描边、钛银主色、一点点冷光点缀、每页顶部一张生成大图。
import 'package:material_ui/material_ui.dart';

const kRed = Color(0xFFD5DAE0); // 主色：钛银（名字沿用 kRed，改一处全 App 跟着变）
const kRedLight = Color(0xFFFFFFFF); // 主色渐变的亮端：白银
const kTitanDark = Color(0xFF8A919A); // 钛银渐变的暗端（拉丝金属的阴影面）
const kOnAccent = Color(0xFF0B0C0F); // 放在钛银底上的字和图标：深色
const kGlow = Color(0xFF98989F); // 2.8 去 AI 味：不再用冰蓝光，点缀改成苹果的系统灰
/// 拉丝钛银渐变：按钮、勾选框、大数字都用它
const kTitanGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFFFFFF), Color(0xFFD5DAE0), Color(0xFF9CA3AC), Color(0xFFE4E8EC)],
  stops: [0, 0.38, 0.72, 1],
);
const kGood = Color(0xFF30D158); // 苹果系统绿：完成、营养
const kNeutral = Color(0xFF9AA0A6);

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

  // 深色（科幻钛银）：深空黑底 + 半透明深色玻璃卡片 + 上亮下暗的极细银色描边
  // 2.8 苹果深色：纯黑底 #000、卡片 #1C1C1E（苹果 secondarySystemBackground）、文字白 / 系统灰 #98989F / #48484A，分隔线 #38383A
  static const darkSet = Bw(
    dark: true,
    canvasTop: Color(0xFF000000),
    canvasBottom: Color(0xFF000000),
    ink: Color(0xFFFFFFFF),
    ink2: Color(0xFF98989F),
    ink3: Color(0xFF48484A),
    hairline: Color(0xFF38383A),
    glassTop: Color(0xFF1C1C1E),
    glassBottom: Color(0xFF1C1C1E),
    edgeTop: Color(0x00FFFFFF),
    edgeBottom: Color(0x00FFFFFF),
    shadowFar: Color(0x00000000),
    shadowNear: Color(0x00000000),
    fill: Color(0x3D767680),
    chip: Color(0x3D767680),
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

/// 2.9.1 苹果系统色（深色模式那一套，和 iPhone 自带 App 一样）。
/// 每个页面一个颜色：今天橙、计划蓝、守护绿、成长薄荷、报告紫、我的粉；子页面也各有一个。
class Ac {
  static const red = Color(0xFFFF453A);
  static const orange = Color(0xFFFF9F0A);
  static const yellow = Color(0xFFFFD60A);
  static const green = Color(0xFF30D158);
  static const mint = Color(0xFF63E6E2);
  static const teal = Color(0xFF40CBE0);
  static const cyan = Color(0xFF64D2FF);
  static const blue = Color(0xFF0A84FF);
  static const indigo = Color(0xFF5E5CE6);
  static const purple = Color(0xFFBF5AF2);
  static const pink = Color(0xFFFF375F);
  static const brown = Color(0xFFAC8E68);
}

/// 大五人格每一项的颜色（像「健康」App 每类数据一个颜色）
const kTraitColor = {'O': Ac.purple, 'C': Ac.blue, 'E': Ac.orange, 'A': Ac.green, 'S': Ac.mint};

/// 当前页面的颜色：TabPage / 子页面放一层，里面的按钮、小标签、图标底块自动跟着变
class PageTint extends InheritedWidget {
  final Color color;
  const PageTint({super.key, required this.color, required super.child});
  static Color of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<PageTint>()?.color ?? Ac.blue;
  @override
  bool updateShouldNotify(PageTint old) => old.color != color;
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
