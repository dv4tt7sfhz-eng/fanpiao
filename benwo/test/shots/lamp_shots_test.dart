// 灯球首页和每一页的截图：SHOTS=1 flutter test test/shots/lamp_shots_test.dart。
// SHOTS_OS=win 画电脑版，pad 画平板横着，padv 竖着；SHOTS_ONLY=home,plan 只拍这几张。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:benwo/ai/talk.dart';
import 'package:benwo/core/rulebook.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/bigfive_page.dart';
import 'package:benwo/ui/brain_page.dart';
import 'package:benwo/ui/growth.dart';
import 'package:benwo/ui/habits.dart';
import 'package:benwo/ui/library.dart';
import 'package:benwo/ui/people.dart';
import 'package:benwo/ui/practice.dart';
import 'package:benwo/ui/review.dart';
import 'package:benwo/ui/scroll_apps.dart';
import 'package:benwo/ui/selftest.dart';
import 'package:benwo/ui/goal_form.dart';
import 'package:benwo/ui/doing.dart';
import 'package:benwo/ui/guard_page.dart';
import 'package:benwo/ui/lock_pages.dart';
import 'package:benwo/ui/mine.dart';
import 'package:benwo/ui/now.dart';
import 'package:benwo/ui/orb.dart';
import 'package:benwo/ui/plan.dart';
import 'package:benwo/ui/report.dart';
import 'package:benwo/ui/road_page.dart';
import 'package:benwo/ui/settings.dart';
import 'package:benwo/ui/setup.dart';
import 'package:benwo/ui/urge.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui_smoke_test.dart' show ch, fakeNative, fakeRoadData, makeStore, roadsFixture;
import 'shots_test.dart' show withFont;

final _env = Platform.environment;
final _out = _env['SHOTS_DIR'] ?? '/tmp/benwo_shots', _fonts = _env['SHOTS_FONTS'] ?? '/home/claude/shots/fonts';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

void main() {
  final skip = _env['SHOTS'] != '1', os = _env['SHOTS_OS'] ?? 'android', only = (_env['SHOTS_ONLY'] ?? '').split(',').where((x) => x.isNotEmpty).toSet();
  setUpAll(() async {
    if (skip) return;
    RuleBook.use(File('assets/rulebook.json').readAsStringSync());
    Tips.use(File('assets/tips.json').readAsStringSync());
    final sc = ['$_fonts/NotoSansSC-Regular.otf', '$_fonts/NotoSansSC-Bold.otf'];
    for (final fam in ['Roboto', 'NotoSansSC', 'FlutterTest']) {
      await _font(fam, sc);
    }
    await _font('MaterialIcons', ['/home/claude/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    await _font('packages/cupertino_icons/CupertinoIcons', ['/root/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf']);
    Directory(_out).createSync(recursive: true);
  });

  testWidgets('灯球', (t) async {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = os == 'win' ? 'win' : 'android';
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      if (c.method == 'roadsDo' && '${c.arguments}'.contains('"page"')) return '{"title":"远山为什么发蓝","text":"几层山叠在一起时，最近的一层是深绿色，远一点的变成灰蓝，最远的几乎和天一样白。\\n山没有变色。变的是你和山之间那层空气。空气越厚，散进来的蓝光越多，山就越蓝。\\n画家很早就会用这个办法画远处的东西。"}';
      return fakeNative(c);
    });
    final phone = os == 'android';
    t.view.physicalSize = switch (os) { 'win' => const Size(1920, 1200), 'pad' => const Size(2000, 1200), 'padv' => const Size(1200, 2000), 'low' => const Size(1080, 1920), _ => const Size(1080, 2340) };
    t.view.devicePixelRatio = switch (os) { 'win' => 1.5, 'pad' => 1.6, 'padv' => 1.5, _ => 3 };
    if (phone) t.view.padding = const FakeViewPadding(top: 96, bottom: 48);
    addTearDown(t.view.reset);
    SceneClock.fixed = double.parse(_env['SHOTS_T'] ?? '14');
    SceneView.stillness.value = true;
    addTearDown(() => SceneView.stillness.value = false);
    fakeRoadData = roadsFixture()..['line'] = '现在挺平稳，想做什么就去做。';
    final key = GlobalKey(), nav = GlobalKey<NavigatorState>(), orb = GlobalKey<OrbPageState>(), s = makeStore()..session = null;
    // 要在真的时间里读：不然图一直读不完
    await t.runAsync(() async {
      await LampArt.load();
      await Slab.load();
    });
    await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            navigatorKey: nav,
            theme: withFont(buildTheme(Brightness.dark)),
            navigatorObservers: [Lamp.routes],
            builder: (_, c) => LampStage(child: c!),
            home: Scaffold(resizeToAvoidBottomInset: false, backgroundColor: Colors.transparent, body: OrbPage(key: orb, store: s)))));
    expect(LampArt.shader, isNotNull);
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await t.pump(const Duration(milliseconds: 50));
    }

    Future<void> shot(String n, [Future<void> Function()? go]) async {
      if (only.isNotEmpty && !only.contains(n)) return;
      if (go != null) await go();
      await settle();
      expect(t.takeException(), isNull, reason: n);
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: os == 'win' || os.startsWith('pad') ? 1 : 1.4);
        File('$_out/o_${os}_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
      debugPrint('截好：$n');
    }

    Future<void> push(String n, Widget p) => shot(n, () async {
          nav.currentState!.popUntil((r) => r.isFirst);
          await settle();
          nav.currentState!.push<void>(MaterialPageRoute(builder: (_) => p));
        });

    await shot('home');
    await shot('tab2', () async => orb.currentState!.turnTo(2));
    await shot('tab5', () async => orb.currentState!.turnTo(5));
    orb.currentState!.turnTo(0);
    await shot('listen', () async => orb.currentState!.open());
    await shot('answer', () async {
      orb.currentState!
        ..ask = '我想过英语四级，每天都没时间背单词'
        ..turn = const TalkTurn('先从小的开始，一天 10 个。放在晚上 7 点半，可以吗？', card: TalkCard(CardKind.plan, title: '背 10 个单词', at: '19:30', day: '每天', min: 10));
      // ignore: invalid_use_of_protected_member
      orb.currentState!.setState(() => orb.currentState!.talk = Spot.answer);
    });
    orb.currentState!.home();
    await shot('plan', () async => orb.currentState!.go(1));
    await shot('record', () async => orb.currentState!.go(2));
    await shot('mine', () async => orb.currentState!.go(3));
    orb.currentState!.home();
    await push('watch', WatchPage(store: s));
    await push('road', RoadPage(store: s, road: 'bored'));
    await push('read', const ReadPage());
    await push('run', RunPage.of('rain'));
    await push('ask', const AskPage(road: 'tired'));
    await push('write', WritePage(store: s));
    await push('focus', FocusPage(store: s));
    await push('urge', UrgePage(store: s));
    await push('guard', GuardPage(store: s));
    await push('report', ReportPage(store: s));
    await push('goals', PlanPage(store: s));
    await push('ai', AiSettingsPage(store: s));
    await push('minepage', MinePage(store: s));
    await push('setup', SetupPage(store: s));
    await push('schedules', SchedulesPage(store: s));
    await push('sched', ScheduleEditPage(store: s, item: s.schedules.first));
    await push('meet', MeetPage(store: s, who: '王同学'));
    await push('habits', HabitsPage(store: s));
    await push('habit', HabitEditPage(store: s));
    await push('growth', GrowthPage(store: s));
    await push('big5', BigFiveResultPage(store: s));
    await push('brain', BrainPage(store: s));
    await push('library', const LibraryPage());
    await push('people', PeoplePage(store: s));
    await push('privacy', const PrivacyPage());
    await push('backup', BackupPage(store: s));
    await push('selftest', const SelfTestPage());
    await push('dayreview', DayReviewPage(store: s));
    await push('goalreview', GoalReviewPage(store: s, goal: s.goals.first));
    await push('goalform', GoalFormPage(store: s));
    await push('apps', ScrollAppsPage(store: s));
    await push('blank', PracticePage(store: s, mode: 'blank'));
    await push('sroad', RoadPage(store: s, road: 'avoid'));
    await t.pumpWidget(const SizedBox());
  }, skip: skip, timeout: const Timeout(Duration(minutes: 12)));
}
