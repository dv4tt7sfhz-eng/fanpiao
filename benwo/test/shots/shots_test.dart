// 给设计师看的截图：把主要页面按真机尺寸画成 PNG（带真的中文字体和图标）。
// 平时不跑；要截图时：SHOTS=1 flutter test test/shots/shots_test.dart
// 图片输出到环境变量 SHOTS_DIR（默认 /tmp/benwo_shots）。
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:benwo/core/rulebook.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/countdown.dart';
import 'package:benwo/ui/growth.dart';
import 'package:benwo/ui/guard_page.dart';
import 'package:benwo/ui/home.dart';
import 'package:benwo/ui/library.dart';
import 'package:benwo/ui/lock_pages.dart';
import 'package:benwo/ui/me.dart';
import 'package:benwo/ui/plan.dart';
import 'package:benwo/ui/practice.dart';
import 'package:benwo/ui/report.dart';
import 'package:benwo/ui/rules_page.dart';
import 'package:benwo/ui/share_card.dart';
import 'package:benwo/ui/today.dart';
import 'package:benwo/ui/urge.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui_smoke_test.dart' show ch, fakeNative, makeStore;

final _env = Platform.environment;
final _out = _env['SHOTS_DIR'] ?? '/tmp/benwo_shots';
final _fonts = _env['SHOTS_FONTS'] ?? '/home/claude/shots/fonts';
final _icons = [
  '/home/claude/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
].firstWhere((f) => File(f).existsSync(), orElse: () => '');
// 没有思源黑体时用系统里的文泉驿正黑（云端机器上有）
List<String> _cjk() {
  final sc = ['$_fonts/NotoSansSC-Regular.otf', '$_fonts/NotoSansSC-Bold.otf'];
  if (sc.every((f) => File(f).existsSync())) return sc;
  return ['/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc'];
}

Future<void> _loadFont(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

/// 截图专用：测试环境没有系统字体，数字和英文会画成方块，所以把主题里的字体都指到加载好的思源黑体
ThemeData withFont(ThemeData t) {
  const f = 'NotoSansSC';
  TextStyle? g(TextStyle? s) => s?.copyWith(fontFamily: f);
  ButtonStyle? b(ButtonStyle? s) => s?.copyWith(textStyle: WidgetStatePropertyAll(g(s.textStyle?.resolve({})) ?? const TextStyle(fontFamily: f)));
  return t.copyWith(
    textTheme: t.textTheme.apply(fontFamily: f),
    appBarTheme: t.appBarTheme.copyWith(titleTextStyle: g(t.appBarTheme.titleTextStyle)),
    chipTheme: t.chipTheme.copyWith(labelStyle: g(t.chipTheme.labelStyle)),
    filledButtonTheme: FilledButtonThemeData(style: b(t.filledButtonTheme.style)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: b(t.outlinedButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(style: b(t.textButtonTheme.style)),
    listTileTheme: t.listTileTheme.copyWith(titleTextStyle: g(t.listTileTheme.titleTextStyle), subtitleTextStyle: g(t.listTileTheme.subtitleTextStyle)),
    snackBarTheme: t.snackBarTheme.copyWith(contentTextStyle: g(t.snackBarTheme.contentTextStyle)),
    inputDecorationTheme: t.inputDecorationTheme.copyWith(hintStyle: g(t.inputDecorationTheme.hintStyle)),
  );
}

void main() {
  final skip = _env['SHOTS'] != '1';

  setUpAll(() async {
    if (skip) return;
    RuleBook.use(File('assets/rulebook.json').readAsStringSync());
    Tips.use(File('assets/tips.json').readAsStringSync());
    final sc = _cjk();
    for (final fam in ['Roboto', 'NotoSansSC', '.SF Pro Text', '.SF UI Text', '.SF Pro Display', 'FlutterTest']) {
      await _loadFont(fam, sc);
    }
    await _loadFont('MaterialIcons', [_icons]);
    await _loadFont('packages/cupertino_icons/CupertinoIcons', ['/root/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf']);
    Directory(_out).createSync(recursive: true);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'android';
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async => fakeNative(c));
  });

  testWidgets('截图', (tester) async {
    final tall = _env['SHOTS_TALL'] == '1';
    tester.view.physicalSize = Size(1080, tall ? 2340 * 3 : 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    final pages = <String, Widget>{
      '01_home_today': HomeShell(store: s),
      '02_today': Scaffold(body: SafeArea(child: TodayPage(store: s, onRoll: () {}))),
      '03_plan': Scaffold(body: SafeArea(child: PlanPage(store: s))),
      '04_guard': Scaffold(body: SafeArea(child: GuardPage(store: s))),
      '05_growth': Scaffold(body: SafeArea(child: GrowthPage(store: s))),
      '06_report': Scaffold(body: SafeArea(child: ReportPage(store: s))),
      '07_me': MePage(store: s, page: true),
      '08_focus': FocusPage(store: s, task: s.goals.first.plan!.days.last.tasks.first),
      '09_urge': UrgePage(store: s),
      '10_rules': RulesPage(store: s),
      '11_library': const LibraryPage(),
      '12_blank': PracticePage(store: s, mode: 'blank'),
      '13_share': ShareCardPage(store: s),
      '14_countdown': CountdownPage(store: s),
      '15_meet': MeetPage(store: s, who: '王同学'),
    };
    final only = _env['SHOTS_ONLY']?.split(',');
    final key = GlobalKey();
    for (final e in pages.entries.where((e) => only == null || only.any((o) => e.key.startsWith(o)))) {
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: withFont(buildTheme(_env['SHOTS_LIGHT'] == '1' ? Brightness.light : Brightness.dark)), home: e.value),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      // 图片是异步解码的：真等一会儿再画几帧
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      tester.takeException();
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 3.0);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/${e.key}${tall ? '_tall' : ''}.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
      // 2.9.1 录动图：SHOTS_ANIM=帧数，每 110 毫秒截一张（会动的 3D 图要真等它解码下一帧）
      final anim = int.tryParse(_env['SHOTS_ANIM'] ?? '') ?? 0;
      for (var f = 0; f < anim; f++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 110)));
        await tester.pump(const Duration(milliseconds: 110));
        await tester.runAsync(() async {
          final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 1.5);
          final data = await img.toByteData(format: ui.ImageByteFormat.png);
          File('$_out/${e.key}_a${f.toString().padLeft(2, '0')}.png').writeAsBytesSync(data!.buffer.asUint8List());
        });
      }
      debugPrint('截好：${e.key}');
    }
    await tester.pumpWidget(const SizedBox());
  }, skip: skip);
}
