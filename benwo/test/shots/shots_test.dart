// 给设计师看的截图：把主要页面按真机尺寸画成 PNG（带真的中文字体和图标）。
// 平时不跑；要截图时：SHOTS=1 flutter test test/shots/shots_test.dart
// 加 SHOTS_OS=ios 画苹果版（iPhone 17 Pro 的尺寸）；换路页和共享屏幕页是苹果原生写的，这里画不出来。
// 图片输出到环境变量 SHOTS_DIR（默认 /tmp/benwo_shots）。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:benwo/core/models.dart';
import 'package:benwo/core/rulebook.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/home.dart';
import 'package:benwo/ui/road_page.dart';
import 'package:benwo/ui/scroll_apps.dart';
import 'package:benwo/ui/setup.dart';
import 'package:benwo/ui/guard_page.dart';
import 'package:benwo/ui/lock_pages.dart';
import 'package:benwo/ui/plan.dart';
import 'package:benwo/ui/report.dart';
import 'package:benwo/ui/apps_picker.dart';
import 'package:benwo/ui/bigfive_page.dart';
import 'package:benwo/ui/brain_page.dart';
import 'package:benwo/ui/goal_form.dart';
import 'package:benwo/ui/growth.dart';
import 'package:benwo/ui/habits.dart';
import 'package:benwo/ui/library.dart';
import 'package:benwo/ui/people.dart';
import 'package:benwo/ui/review.dart';
import 'package:benwo/ui/selftest.dart';
import 'package:benwo/ui/settings.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader, MethodCall;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui_smoke_test.dart' show ch, fakeNative, fakeRoadData, makeStore, roadsFixture;

final _env = Platform.environment;
final _out = _env['SHOTS_DIR'] ?? '/tmp/benwo_shots';
final _fonts = _env['SHOTS_FONTS'] ?? '/home/claude/shots/fonts';
final _ios = _env['SHOTS_OS'] == 'ios';
final _win = _env['SHOTS_OS'] == 'win';
const _icons = '/home/claude/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';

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

/// 苹果端会给的数据（和 RoadStore.swift 里的格式一样）
const _share = {
  'on': true, 'last': '抖音', 'minutes': 99, 'flips': 237, 'endedBy': '', 'ever': true,
  'text': '抖音 39 分，划了 179 下，多是科技、搞笑、航拍影视\n学习通 24 分，多是学习\nB 站 18 分，在看课\n小红书 12 分，多是旅行',
};

Object? _iosNative(MethodCall c) {
  switch (c.method) {
    case 'status':
      return {'platform': 'ios', 'supported': true, 'authorized': true, 'canLock': true, 'selected': 6, 'shielded': true, 'allowUntil': 0.0, 'lockWatching': false, 'notify': true, 'watching': true, 'shareReady': true};
    case 'usagePeaks':
      return null;
    case 'apps':
      return jsonEncode([for (final (k, l, t) in const [('douyin', '抖音', 'shortvideo'), ('xhs', '小红书', 'social'), ('bili', '哔哩哔哩', 'video'), ('weibo', '微博', 'social'), ('wechat', '微信', 'chat')]) {'pkg': k, 'label': l, 'cat': t}]);
    case 'data':
      final d = jsonDecode(fakeNative(c) as String) as Map;
      return jsonEncode({'usage': d['usage'], 'events': [], 'analyses': d['analyses'], 'dayText': _share['text']});
  }
  return fakeNative(c);
}

void main() {
  final skip = _env['SHOTS'] != '1';

  setUpAll(() async {
    if (skip) return;
    RuleBook.use(File('assets/rulebook.json').readAsStringSync());
    Tips.use(File('assets/tips.json').readAsStringSync());
    final sc = ['$_fonts/NotoSansSC-Regular.otf', '$_fonts/NotoSansSC-Bold.otf'];
    for (final fam in ['Roboto', 'NotoSansSC', '.SF Pro Text', '.SF UI Text', '.SF Pro Display', 'FlutterTest']) {
      await _loadFont(fam, sc);
    }
    await _loadFont('MaterialIcons', [_icons]);
    await _loadFont('packages/cupertino_icons/CupertinoIcons', ['/root/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf']);
    Directory(_out).createSync(recursive: true);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = _ios ? 'ios' : 'android';
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async => _ios ? _iosNative(c) : fakeNative(c));
  });

  testWidgets('截图', (tester) async {
    final tall = _env['SHOTS_TALL'] == '1';
    final h = _ios ? 2622.0 : 2340.0;
    // SHOTS_OS=win 画电脑版（1280×800）
    tester.view.physicalSize = _win ? const Size(1920, 1200) : Size(_ios ? 1206 : 1080, tall ? h * 3 : h);
    tester.view.devicePixelRatio = _win ? 1.5 : 3.0;
    addTearDown(tester.view.reset);
    // 测试环境没有状态栏，这里假装有一条
    tester.view.padding = _win ? FakeViewPadding.zero : _ios ? const FakeViewPadding(top: 186, bottom: 102) : const FakeViewPadding(top: 96, bottom: 72);
    addTearDown(tester.view.resetPadding);
    final s = makeStore();
    final at = DateTime.now().add(const Duration(hours: 3)).millisecondsSinceEpoch;
    final n = DateTime.now();
    int hm(int h) => h.clamp(0, 23);
    // 三张图：白天、夜里、有事要做。用作息把「现在」固定成白天或夜里
    AppStore day() => makeStore()..profile = Profile(sleep: '${hm((n.hour + 8) % 24)}:00', wake: '${hm((n.hour + 20) % 24)}:00');
    AppStore night() => makeStore()..profile = Profile(sleep: '${n.hour}:00', wake: '${(n.hour + 2) % 24}:00');
    final pages = <String, (Widget Function(), Map<String, dynamic>, List<String>)>{
      '01_setup1': (() => SetupPage(store: makeStore()), roadsFixture(), const []),
      '02_setup2': (() => SetupPage(store: makeStore()), roadsFixture(), const ['开始']),
      '03_setup3': (() => SetupPage(store: makeStore()), roadsFixture(), const ['开始', '下一步']),
      '04_setup4': (() => SetupPage(store: makeStore()), roadsFixture(), const ['开始', '下一步', '下一步']),
      '05_setup5': (() => SetupPage(store: makeStore()), roadsFixture(), const ['开始', '下一步', '下一步', '下一步']),
      '06_now_day': (() => HomeShell(store: day()), roadsFixture(), const []),
      '07_now_night': (() => HomeShell(store: night()), roadsFixture('observe'), const []),
      '08_now_avoid': (() => HomeShell(store: day()), roadsFixture('swap', {'start': at, 'end': at + 3600000, 'on': false})..['line'] = '有事还没做，只写 2 分钟就算开始。', const []),
      '09_road': (() => RoadPage(store: s, road: 'bored'), roadsFixture(), const []),
      '10_mine': (() => HomeShell(store: s), roadsFixture(), const ['我']),
      '11_scroll_apps': (() => ScrollAppsPage(store: s), roadsFixture(), const []),
      '12_guard': (() => GuardPage(store: s), roadsFixture(), const []),
      '13_focus': (() => FocusPage(store: s, task: s.goals.first.plan!.days.last.tasks.first), roadsFixture(), const []),
      '14_plan': (() => PlanPage(store: s), roadsFixture(), const []),
      if (_ios) '15_report': (() => ReportPage(store: s), roadsFixture(), const []),
      if (_ios) '16_now_shareoff': (() => HomeShell(store: day()), roadsFixture()..['share'] = {'on': false, 'last': '', 'minutes': 0, 'flips': 0, 'text': '', 'endedBy': '', 'ever': false}, const []),
      '20_wait': (() => FrictionPage(store: s), roadsFixture(), const []),
      '21_selftest': (() => const SelfTestPage(), roadsFixture(), const []),
      '22_picker': (() => const AppsPickerPage(title: '专注时还能用的 App', selected: ['com.tencent.mm'], hint: '只选学习真正要用的。'), roadsFixture(), const []),
      '23_brain': (() => BrainPage(store: s), roadsFixture(), const []),
      '24_ai': (() => AiSettingsPage(store: s), roadsFixture(), const []),
      '25_backup': (() => BackupPage(store: s), roadsFixture(), const []),
      '26_privacy': (() => const PrivacyPage(), roadsFixture(), const []),
      '27_library': (() => const LibraryPage(), roadsFixture(), const []),
      '28_ruletips': (() => RuleTipsPage(rule: RuleBook.byId('open')!), roadsFixture(), const []),
      '29_habits': (() => HabitsPage(store: s), roadsFixture(), const []),
      '30_habit_edit': (() => HabitEditPage(store: s), roadsFixture(), const []),
      '31_growth': (() => GrowthPage(store: s), roadsFixture(), const []),
      '32_bf_intro': (() => BigFiveTestPage(store: s), roadsFixture(), const []),
      '33_bf_q': (() => BigFiveTestPage(store: s), roadsFixture(), const ['开始']),
      '34_bf_result': (() => BigFiveResultPage(store: s), roadsFixture(), const []),
      '35_people': (() => PeoplePage(store: s), roadsFixture(), const []),
      '36_goal_new': (() => GoalFormPage(store: s), roadsFixture(), const []),
      '37_routine': (() => GoalFormPage(store: s, profileOnly: true), roadsFixture(), const []),
      '38_report': (() => ReportPage(store: s), roadsFixture(), const []),
      '39_review': (() => DayReviewPage(store: s), roadsFixture(), const []),
      '40_goal_review': (() => GoalReviewPage(store: s, goal: s.goals.first), roadsFixture(), const []),
    };
    SceneClock.fixed = double.parse(_env['SHOTS_T'] ?? '14');
    final only = _env['SHOTS_ONLY']?.split(',');
    final key = GlobalKey();
    for (final e in pages.entries.where((e) => only == null || only.any((o) => e.key.startsWith(o)))) {
      final (build, data, taps) = e.value;
      fakeRoadData = _ios ? {'share': _share, ...data} : data;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: withFont(buildTheme(Brightness.dark)),
          builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(double.parse(_env['SHOTS_SCALE'] ?? '1'))), child: child!),
          home: build(),
        ),
      ));
      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      await settle();
      for (final t in taps) {
        await tester.tap(find.text(t).last);
        await settle();
      }
      // 图片是异步解码的：真等一会儿再画几帧
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 700)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull, reason: e.key);
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: _win ? 1.5 : 2.0);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/${e.key}${tall ? '_tall' : ''}.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
      debugPrint('截好：${e.key}');
    }
    await tester.pumpWidget(const SizedBox());
  }, skip: skip);
}
