// 灯球首页和每一页的截图：SHOTS=1 flutter test test/shots/lamp_shots_test.dart。
// SHOTS_OS=win 画电脑版，pad 画平板横着，padv 竖着；SHOTS_ONLY=home,plan 只拍这几张。
// SHOTS_SCALE=1.5 放大系统字；SHOTS_REDUCE=1 开「减弱动态效果」。长页往下翻的几屏叫 名字_2、_3。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:benwo/ai/talk.dart';
import 'package:benwo/core/dates.dart';
import 'package:benwo/core/more_models.dart';
import 'package:benwo/core/rulebook.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/core/grow.dart';
import 'package:benwo/ui/diary.dart';
import 'package:benwo/ui/grow_page.dart';
import 'package:benwo/ui/save_brain.dart';
import 'package:benwo/ui/apps_picker.dart';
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
            builder: (c, child) => MediaQuery(
                data: MediaQuery.of(c).copyWith(
                    textScaler: _env['SHOTS_SCALE'] == null ? null : TextScaler.linear(double.parse(_env['SHOTS_SCALE']!)), disableAnimations: _env['SHOTS_REDUCE'] == '1' ? true : null),
                child: LampStage(child: child!)),
            home: Scaffold(resizeToAvoidBottomInset: false, backgroundColor: Colors.transparent, body: OrbPage(key: orb, store: s)))));
    expect(LampArt.shader, isNotNull);
    SceneClock.fixed = SceneClock.fixed! + 2; // 开场从黑里亮起来那一下已经过了
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await t.pump(const Duration(milliseconds: 50));
    }

    Future<void> save(String n) async {
      expect(t.takeException(), isNull, reason: n);
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: os == 'win' || os.startsWith('pad') ? 1 : 1.4);
        File('$_out/o_${os}_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
      debugPrint('截好：$n');
    }

    Future<void> shot(String n, [Future<void> Function()? go]) async {
      if (only.isNotEmpty && !only.contains(n)) return;
      if (go != null) await go();
      await settle();
      await save(n);
    }

    Future<void> push(String n, Widget p) => shot(n, () async {
          nav.currentState!.popUntil((r) => r.isFirst);
          await settle();
          nav.currentState!.push<void>(MaterialPageRoute(builder: (_) => p));
        });

    // 长页：往下翻着拍，最多再拍三屏
    Future<void> page(String n, Widget p) async {
      if (only.isNotEmpty && !only.contains(n)) return;
      await push(n, p);
      final lists = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
      if (lists.evaluate().isEmpty) return;
      final pos = t.state<ScrollableState>(lists.first).position;
      for (var i = 2; i <= 4 && pos.pixels < pos.maxScrollExtent - 8; i++) {
        pos.jumpTo((pos.pixels + pos.viewportDimension * 0.85).clamp(0.0, pos.maxScrollExtent));
        await settle();
        await save('${n}_$i');
      }
    }

    await shot('home');
    await shot('news', () async {
      // ignore: invalid_use_of_protected_member
      orb.currentState!.setState(() => orb.currentState!.data['notice'] = '看了 3 天。从今天开始，你伸手的时候它会出现。');
    });
    // ignore: invalid_use_of_protected_member
    orb.currentState!.setState(() => orb.currentState!.data.remove('notice'));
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
    await shot('keys', () async {
      orb.currentState!.home();
      t.view.viewInsets = FakeViewPadding(bottom: (os == 'padv' ? 430 : (os == 'pad' ? 380 : 320)) * t.view.devicePixelRatio);
      await orb.currentState!.open();
    });
    t.view.resetViewInsets();
    orb.currentState!.home();
    // 会动的几张：钟自己往前拨，拨到那一下停住
    Future<void> live(String n, double secs, void Function() go) async {
      if (only.isNotEmpty && !only.contains(n)) return;
      final at = SceneClock.fixed!;
      await settle();
      SceneView.stillness.value = false;
      await t.pump();
      go();
      for (var i = 0.0; i < secs; i += 0.02) {
        SceneClock.fixed = SceneClock.fixed! + 0.02;
        await t.pump(const Duration(milliseconds: 20));
      }
      await shot(n);
      SceneClock.fixed = at;
      SceneView.stillness.value = true;
      await t.pump(const Duration(seconds: 3));
    }

    await live('press', 0.16, () => Lamp.me.press(0, const Offset(-0.2, 0.1)));
    Lamp.me.release();
    await live('turn', 0.17, () => orb.currentState!.turnTo(2));
    orb.currentState!.home();
    void talk(Spot m) {
      orb.currentState!
        ..ask = '我想过英语四级，每天都没时间背单词'
        ..turn = const TalkTurn('先从小的开始，一天 10 个。放在晚上 7 点半，可以吗？', card: TalkCard(CardKind.plan, title: '背 10 个单词', at: '19:30', day: '每天', min: 10))
        // ignore: invalid_use_of_protected_member
        ..setState(() => orb.currentState!.talk = m);
    }

    await live('think', 3, () => talk(Spot.think));
    for (final (n, secs) in const [('bloom', 0.35), ('bloom2', 0.8), ('bloom3', 1.4)]) {
      talk(Spot.think);
      await live(n, secs, () {
        talk(Spot.answer);
        Lamp.me.bloom();
      });
    }
    orb.currentState!.home();
    await shot('live', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      s.session = LockSession(title: '写实验报告', start: now - 9 * 60000, end: now + 16 * 60000);
      fakeRoadData['calm'] = {'start': now - 20 * 60000, 'end': now + 40 * 60000, 'on': true};
      await orb.currentState!.refresh();
    });
    s.session = null;
    fakeRoadData.remove('calm');
    await orb.currentState!.refresh();
    await shot('ask2', () async {
      showDialog<bool>(
          context: nav.currentContext!,
          builder: (c) => MetalDialog(title: const Text('要联网才听得懂'), content: const Text('这台手机自己认不了中文，要把你说话的声音传给系统的识别服务。本我不留录音。'), actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('我打字')),
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('可以')),
              ])).ignore();
    });
    await shot('ask3', () async {
      nav.currentState!.pop();
      showDialog<bool>(
          context: nav.currentContext!,
          builder: (c) => MetalDialog(title: const Text('守护还没打开'), content: const Text('先打开无障碍服务「本我守护」，专注时才能锁住其他 App。'), actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('先这样开始')),
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('去打开守护')),
              ])).ignore();
    });
    if (only.isEmpty || only.contains('ask3')) nav.currentState!.pop();
    await shot('plan', () async => orb.currentState!.go(1));
    await shot('record', () async => orb.currentState!.go(2));
    await shot('mine', () async => orb.currentState!.go(3));
    orb.currentState!.home();
    await page('watch', WatchPage(store: s));
    await page('road', RoadPage(store: s, road: 'bored'));
    await page('read', const ReadPage());
    await page('run', RunPage.of('rain'));
    await page('ask', const AskPage(road: 'tired'));
    await page('write', WritePage(store: s));
    await page('focus', FocusPage(store: s));
    await page('urge', UrgePage(store: s));
    await page('guard', GuardPage(store: s));
    await page('report', ReportPage(store: s));
    await page('goals', PlanPage(store: s));
    await page('ai', AiSettingsPage(store: s));
    await page('minepage', MinePage(store: s));
    await push('setup', SetupPage(store: s));
    for (var i = 2; i <= 5 && (only.isEmpty || only.contains('setup')); i++) {
      await t.tap(find.byType(PrimaryButton).hitTestable().last);
      await settle();
      await settle(); // 字晚一点才出来
      await save('setup$i');
    }
    await page('schedules', SchedulesPage(store: s));
    await page('sched', ScheduleEditPage(store: s, item: s.schedules.first));
    await page('meet', MeetPage(store: s, who: '王同学'));
    await page('habits', HabitsPage(store: s));
    await page('habit', HabitEditPage(store: s));
    await page('growth', GrowthPage(store: s));
    await page('big5', BigFiveResultPage(store: s));
    await page('brain', BrainPage(store: s));
    await page('library', const LibraryPage());
    await page('people', PeoplePage(store: s));
    await page('privacy', const PrivacyPage());
    await page('backup', BackupPage(store: s));
    await page('selftest', const SelfTestPage());
    await page('dayreview', DayReviewPage(store: s));
    await page('diary', DiaryPage(store: s));
    s.diaries = [
      DayDiary(date: todayStr(), text: '早上背了一会儿单词，又看了一节线性代数的网课，差不多一个小时。中午没怎么碰手机。晚上本来想写实验报告，先刷了半个多小时短视频，后来专注了 25 分钟，写完了第一段。', ai: true, ask: '线性代数那节课，用一句话讲给室友听，怎么说？', think: '矩阵相乘就是把两次变换连着做。'),
      DayDiary(date: addDays(todayStr(), -1), text: '下午多半在刷信息流，30 分钟。晚上主要在学习，45 分钟。'),
    ];
    await page('diary2', DiaryPage(store: s));
    final n0 = DateTime.now().millisecondsSinceEpoch, had = s.session;
    s.session = LockSession(kind: 'save', title: '救大脑', start: n0 - 20000, end: n0 + 160000);
    await page('save', SaveBrainPage(store: s));
    s.session = LockSession(kind: 'save', title: '救大脑', start: n0 - 190000, end: n0 - 10000);
    await page('save2', SaveBrainPage(store: s));
    s.session = had;
    await page('grow0', GrowPage(store: s));
    s.animal = '猫头鹰';
    s.grown['猫头鹰'] = Grown(stage: 3, times: {'a1s3t1': 2, 'a1s3t2': 2, 'a1s3t3': 1});
    await page('grow', GrowPage(store: s));
    Grow.did(s.growing, (await Grow.all()).first.stages[2].tasks.first, todayStr());
    await page('growdone', GrowPage(store: s));
    final h0 = s.habits.first;
    await shot('leave', () async {
      nav.currentState!.popUntil((r) => r.isFirst);
      await settle();
      nav.currentState!.push<void>(MaterialPageRoute(builder: (_) => HabitEditPage(store: s, habit: h0))).ignore();
      await settle();
      await t.tap(find.byTooltip('删除'));
    });
    if (only.isEmpty || only.contains('leave')) nav.currentState!.popUntil((r) => r.isFirst);
    await shot('savehome', () async {
      nav.currentState!.popUntil((r) => r.isFirst);
      s.session = LockSession(kind: 'save', title: '救大脑', start: DateTime.now().millisecondsSinceEpoch - 20000, end: DateTime.now().millisecondsSinceEpoch + 160000);
      await orb.currentState!.refresh();
    });
    s.session = null;
    await page('goalreview', GoalReviewPage(store: s, goal: s.goals.first));
    await page('goalform', GoalFormPage(store: s));
    await page('apps', ScrollAppsPage(store: s));
    await page('blank', PracticePage(store: s, mode: 'blank'));
    await page('sroad', RoadPage(store: s, road: 'avoid'));
    await page('troad', RoadPage(store: s, road: 'tired'));
    await page('big5test', BigFiveTestPage(store: s));
    await page('ruletips', RuleTipsPage(rule: RuleBook.byId('adult')!));
    await page('friction', FrictionPage(store: s));
    await page('picker', const AppsPickerPage(title: '专注时还能用的 App', selected: ['com.tencent.mm'], hint: '只选学习要用的。电话、短信、闹钟一直能用。'));
    await page('stretch', RunPage.of('stretch'));
    await page('step', WritePage(store: s, step: true));
    await shot('calm', () async {
      nav.currentState!.popUntil((r) => r.isFirst);
      await settle();
      showCalm(nav.currentContext!);
    });
    await shot('session', () async {
      nav.currentState!.popUntil((r) => r.isFirst);
      await settle();
      final now = DateTime.now().millisecondsSinceEpoch;
      s.session = LockSession(title: '写实验报告', start: now - 9 * 60000, end: now + 16 * 60000);
      nav.currentState!.push<void>(MaterialPageRoute(builder: (_) => SessionPage(store: s)));
    });
    s.session = null;
    await t.pumpWidget(const SizedBox());
  }, skip: skip, timeout: const Timeout(Duration(minutes: 12)));
}
