// 首页灯球：六个分页、四块板、底栏、跟灯球说话、做一件小事、几种屏幕尺寸
import 'dart:convert';

import 'package:benwo/ai/talk.dart' show todoToday;
import 'package:benwo/core/more_models.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/doing.dart';
import 'package:benwo/ui/lock_pages.dart';
import 'package:benwo/ui/mine.dart';
import 'package:benwo/ui/now.dart';
import 'package:benwo/ui/orb.dart';
import 'package:benwo/ui/practice.dart';
import 'package:benwo/ui/save_brain.dart';
import 'package:benwo/ui/road_page.dart';
import 'package:benwo/ui/tabs.dart';
import 'package:benwo/ui/urge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ui_smoke_test.dart' show ch, fakeNative, fakeRoadData, makeStore, opened, ops, roadsFixture, roadsReply;

/// 原生部分被叫过哪些方法、系统有没有被要求退出 App
final calls = <MethodCall>[];
int exits = 0;

/// 灯球那一层垫在 Navigator 后面，和 main.dart 一样
Future<void> pumpApp(WidgetTester t, Widget home, {Size size = const Size(393, 852), double scale = 1}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox()); // 观察者同时只能挂在一个 Navigator 上
  await t.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.dark),
      navigatorObservers: [Lamp.routes],
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: LampStage(child: child!)),
      home: home));
  await go(t);
}

/// 画面会动的时候不能 pumpAndSettle：灯球一直在动
Future<void> go(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms; i += 100) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(t.takeException(), isNull);
}

Future<OrbPageState> open(WidgetTester t, {AppStore? store, Size size = const Size(393, 852), double scale = 1}) async {
  final s = store ?? (makeStore()..session = null);
  await pumpApp(t, Scaffold(backgroundColor: Colors.transparent, body: OrbPage(store: s)), size: size, scale: scale);
  return t.state<OrbPageState>(find.byType(OrbPage));
}

Future<void> close(WidgetTester t) async {
  await t.pump(const Duration(seconds: 3)); // 小提示自己收走
  await t.pumpWidget(const SizedBox());
}

Offset pad(int i) => Lamp.me.fit.rect(Lamp.me.pads[i]).center;

Future<void> tapPad(WidgetTester t, int i) async {
  await t.tapAt(pad(i));
  await go(t);
}

Future<void> tapOn(WidgetTester t, Finder f) async {
  await t.tap(f);
  await go(t);
}

Future<void> back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await go(t);
}

/// 点灯球、打一句话、发出去
Future<void> say(WidgetTester t, String q) async {
  await t.tapAt(Lamp.me.ball);
  await go(t);
  await t.enterText(find.byType(TextField), q);
  await t.tap(find.byTooltip('发出去'));
  await go(t, 1600);
}

/// 灯球下面那一条（每页都有的底栏字，和页面标题重名，取最后一个）
Finder bar(String name) => find.text(name).last;

Iterable<Map> did(String op) => ops.where((o) => o['op'] == op);

/// 计时用的是真的时钟：真等一会儿
Future<void> wait(WidgetTester t, int ms) async {
  await t.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'win';
    fakeRoadData = roadsFixture();
    ops.clear();
    opened.clear();
    calls.clear();
    exits = 0;
    roadsReply = '';
    Lamp.me.go(Spot.home);
    final m = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    m.setMockMethodCallHandler(ch, (c) async {
      calls.add(c);
      return fakeNative(c);
    });
    m.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'SystemNavigator.pop') exits++;
      return null;
    });
  });
  tearDown(() {
    SceneView.stillness.value = true;
    ReadSize.big.value = false;
  });

  testWidgets('六个分页，每页四块板', (t) async {
    final p = await open(t);
    const titles = [
      ['今天', '专注', '守护', '救大脑'],
      ['15 分钟', '25 分钟', '45 分钟', '见面'],
      ['累', '无聊', '躲事', '守护'],
      ['1 分钟', '5 分钟', '一直放', '声音'],
      ['读 1 页', '换一篇', '字', '我的书'],
      ['留白', '冲浪', '闭眼', '拉伸'],
    ];
    for (var i = 0; i < orbTabs.length; i++) {
      await tapOn(t, bar(orbTabs[i]));
      expect(p.tab, i);
      expect([for (final x in p.pads) x.title], titles[i], reason: orbTabs[i]);
      for (var k = 0; k < 4; k++) {
        final at = t.getCenter(find.text(titles[i][k]).first);
        expect(Lamp.me.fit.rect(Lamp.me.pads[k]).contains(at), true, reason: '${titles[i][k]} 写在自己那块板上');
        expect(Lamp.me.fit.pad(pad(k)), k);
      }
    }
    await close(t);
  });

  testWidgets('正在救大脑：倒数写在「救大脑」那一块上，不多出一块一样的', (t) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final p = await open(t, store: makeStore()..session = LockSession(kind: 'save', title: '救大脑', start: now - 60000, end: now + 120000));
    expect([for (final x in p.pads) x.title], ['今天', '专注', '守护', '救大脑']);
    expect(p.pads[3].sub, startsWith('还剩 '));
    await tapPad(t, 3);
    expect(find.byType(SaveBrainPage), findsOneWidget);
    await close(t);
  });

  testWidgets('按每一块板的真实位置点下去，打开该打开的', (t) async {
    final pages = <(int, int), Type>{
      (0, 0): SessionPage, (0, 1): SessionPage, (0, 2): WatchPage, (0, 3): SaveBrainPage, //
      (1, 0): SessionPage, (1, 1): SessionPage, (1, 2): SessionPage, (1, 3): MeetPage,
      (2, 0): RoadPage, (2, 1): RoadPage, (2, 2): RoadPage, (2, 3): WatchPage,
      (3, 0): RunPage, (3, 1): RunPage, (3, 2): RunPage,
      (4, 0): ReadPage,
      (5, 0): PracticePage, (5, 1): UrgePage, (5, 2): RunPage, (5, 3): RunPage,
    };
    for (final e in pages.entries) {
      final (tab, i) = e.key;
      final s = makeStore()..session = null;
      final p = await open(t, store: s);
      p.turnTo(tab);
      await go(t);
      await tapPad(t, i);
      expect(find.byType(e.value), findsOneWidget, reason: '${orbTabs[tab]} 第 $i 块');
      switch (e.value) {
        case const (SessionPage):
          final x = s.session!;
          expect((x.end - x.start) ~/ 60000, tab == 0 ? 25 : const [15, 25, 45][i]);
          if ((tab, i) == (0, 0)) expect(x.title, todoToday(s).first.title);
        case const (RoadPage):
          expect(t.widget<RoadPage>(find.byType(RoadPage)).road, const ['tired', 'bored', 'avoid'][i]);
        case const (RunPage):
          final r = t.widget<RunPage>(find.byType(RunPage));
          expect((r.title, r.minutes), tab == 3 ? ('雨声', const [1, 5, 0][i]) : (const ['闭眼', '拉伸'][i - 2], 1));
          expect(Lamp.me.spot, Spot.run);
      }
      await t.pumpWidget(const SizedBox());
      Lamp.me.go(Spot.home);
    }
  });

  testWidgets('不换页的几块：换声音、换一篇、字大小、我的书', (t) async {
    final p = await open(t);
    p.turnTo(3);
    await go(t);
    for (final name in ['海浪', '白噪音', '雨声']) {
      await tapPad(t, 3);
      expect(p.pads[3].sub, name);
    }
    p.turnTo(4);
    await go(t);
    ops.clear();
    await tapPad(t, 1);
    expect(did('turn').length, 1);
    await tapPad(t, 2);
    expect((ReadSize.big.value, p.pads[2].sub), (true, '大'));
    await tapPad(t, 3);
    expect(calls.where((c) => c.method == 'pickBook').length, 1);
    expect(Lamp.me.spot, Spot.home);
    await close(t);
  });

  testWidgets('横着甩一下换分页，左右键也行，两头接得上', (t) async {
    SceneView.stillness.value = false;
    final p = await open(t);
    Future<void> fling(double dx) async {
      await t.flingFrom(pad(2), Offset(dx, 0), 1200);
      await go(t);
    }

    await fling(-200);
    expect((p.tab, p.pads.first.title), (1, '15 分钟'));
    await fling(200);
    expect((p.tab, p.pads.first.title), (0, '今天'));
    await fling(200);
    expect(p.tab, 5);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await go(t);
    expect(p.tab, 0);
    expect(find.byType(SessionPage), findsNothing, reason: '甩的时候不算点了那块板');
    p.home();
    await close(t);
  });

  testWidgets('底栏打开三页，灯球让开再回来；返回键先回首页', (t) async {
    final p = await open(t);
    expect(Lamp.me.spot, Spot.home);
    for (final (i, type) in [(1, PlanTab), (2, RecordPage), (3, MinePage)]) {
      await tapOn(t, bar(orbNav[i]));
      expect(find.byType(type), findsOneWidget);
      expect((p.nav, Lamp.me.spot), (i, Spot.page));
      await tapOn(t, bar('主页'));
      expect(find.byType(type), findsNothing);
      expect((p.nav, Lamp.me.spot), (0, Spot.home));
      await tapOn(t, bar(orbNav[i]));
      await back(t);
      expect((p.nav, Lamp.me.spot, exits), (0, Spot.home, 0));
    }
    await back(t);
    expect(exits, 1, reason: '在首页按返回才离开');
    await close(t);
  });

  testWidgets('开一页做事：灯球过去，退回来还在原处', (t) async {
    final p = await open(t);
    for (final (nav, spot) in [(0, Spot.home), (1, Spot.page)]) {
      p.go(nav);
      await go(t);
      expect(Lamp.me.spot, spot);
      t.state<NavigatorState>(find.byType(Navigator)).push(MaterialPageRoute(builder: (_) => RunPage.of('eyes')));
      await go(t);
      expect(Lamp.me.spot, Spot.run);
      await back(t);
      expect((find.byType(RunPage).evaluate().length, Lamp.me.spot, p.nav), (0, spot, nav));
    }
    await close(t);
  });

  testWidgets('跟灯球说话：听、想、答，「放进去」真的排进计划', (t) async {
    SceneView.stillness.value = false;
    // 读过一次的仓库才会真的存
    SharedPreferences.setMockInitialValues({'benwo.data.v1': jsonEncode((jsonDecode(makeStore().exportBackup()) as Map)['data'])});
    final s = AppStore();
    await s.load();
    final p = await open(t, store: s);
    int count() => s.active!.plan!.days.fold(0, (a, d) => a + d.tasks.where((k) => k.title == '背单词').length);
    await t.tapAt(Lamp.me.ball);
    await go(t);
    expect((p.talk, Lamp.me.spot), (Spot.listen, Spot.listen));
    expect(find.text('说说看'), findsOneWidget);
    await t.enterText(find.byType(TextField), '我想背单词');
    await t.tap(find.byTooltip('发出去'));
    await t.pump(const Duration(milliseconds: 100));
    expect((p.talk, Lamp.me.spot), (Spot.think, Spot.think));
    expect(find.text('在想'), findsOneWidget);
    await go(t, 2000);
    expect((p.talk, Lamp.me.spot), (Spot.answer, Spot.answer));
    expect(find.text('放进计划'), findsOneWidget);
    expect(count(), 0, reason: '按了卡片才动');
    await tapOn(t, find.text('放进去'));
    // 每天：三天各一件；今天 19:30 过了的话从明天开始
    expect(count(), DateTime.now().hour * 60 + DateTime.now().minute > 19 * 60 + 30 ? 2 : 3);
    expect(find.text('放进去了'), findsOneWidget);
    expect((p.talk, Lamp.me.spot), (null, Spot.home));
    final again = AppStore();
    await again.load();
    expect(again.active!.plan!.days.expand((d) => d.tasks).where((k) => k.title == '背单词'), isNotEmpty, reason: '存下来了');
    await close(t);
  });

  testWidgets('「先不用」、返回键、返回按钮、Esc 都回首页，什么都不改', (t) async {
    final s = makeStore()..session = null;
    final p = await open(t, store: s);
    final before = jsonEncode(s.active!.toJson());
    void atHome() => expect((p.talk, Lamp.me.spot, exits), (null, Spot.home, 0));
    await t.tapAt(Lamp.me.ball);
    await go(t);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await go(t);
    atHome();
    await say(t, '我想背单词');
    await tapOn(t, find.text('先不用'));
    atHome();
    await say(t, '我想背单词');
    await back(t);
    atHome();
    await say(t, '我想背单词');
    await tapOn(t, find.byTooltip('返回'));
    atHome();
    expect(jsonEncode(s.active!.toJson()), before);
    // 从「计划」右上角的话筒进来，返回还在「计划」
    await tapOn(t, bar('计划'));
    await tapOn(t, find.byTooltip('说一句，排进去'));
    expect(p.talk, Spot.listen);
    await back(t);
    expect((p.talk, p.nav, Lamp.me.spot), (null, 1, Spot.page));
    await close(t);
  });

  testWidgets('每种卡片按下去去到该去的地方', (t) async {
    SceneView.stillness.value = false;
    Future<AppStore> ask(String q) async {
      await t.pumpWidget(const SizedBox());
      Lamp.me.go(Spot.home);
      final s = makeStore()..session = null;
      await open(t, store: s);
      await say(t, q);
      return s;
    }

    await ask('好累');
    await tapOn(t, find.text('去听'));
    expect(t.widget<RunPage>(find.byType(RunPage)).rain, true);
    await back(t);
    expect(Lamp.me.spot, Spot.home);

    await ask('好无聊');
    await tapOn(t, find.text('去读'));
    expect(find.byType(ReadPage), findsOneWidget);

    final cut = await ask('刷得停不下来');
    await tapOn(t, find.text('断开'));
    expect(find.byType(SaveBrainPage), findsOneWidget);
    expect(cut.session!.kind, 'save');

    await ask('不想写作业');
    await tapOn(t, find.text('去写'));
    expect(find.byType(WritePage), findsOneWidget);

    var s = await ask('我要自习');
    await tapOn(t, find.text('开始'));
    expect(find.byType(SessionPage), findsOneWidget);
    expect(s.session!.end - s.session!.start, 25 * 60000);

    s = await ask('今天干嘛');
    final first = todoToday(s).first.title;
    await tapOn(t, find.text('开始'));
    expect(s.session!.title, first);

    s = await ask('背完了');
    final task = todoToday(s).first;
    await tapOn(t, find.text('记上'));
    expect(task.done, true);
    expect(find.text('记上了'), findsOneWidget);

    await ask('为什么拦我');
    await tapOn(t, find.text('去看看'));
    expect(find.byType(RoadPage), findsOneWidget);

    await ask('我不想活了');
    await tapOn(t, find.text('打过去'));
    expect(calls.where((c) => c.method == 'dial').single.arguments, '12356');
    await close(t);
  });

  testWidgets('「看看演示」自己走一遍，计划和记录一点不动', (t) async {
    final s = makeStore()..session = null;
    final p = await open(t, store: s);
    String snap() => jsonEncode((jsonDecode(s.exportBackup()) as Map)['data']);
    final before = snap();
    ops.clear();
    await t.tap(find.text('看看演示'));
    await go(t, 7000);
    expect((p.demo, p.talk), (true, Spot.answer));
    expect(find.text('背 10 个单词'), findsOneWidget);
    expect(find.text('放进去'), findsNothing);
    await tapOn(t, find.text('知道了'));
    expect((p.demo, p.talk, Lamp.me.spot), (false, null, Spot.home));
    // 走到一半退出来，后面的字不再往下打
    p.play();
    await go(t, 1800);
    await back(t);
    await go(t, 6000);
    expect(p.talk, null);
    expect(snap(), before);
    expect(ops.where((o) => o['op'] != 'page'), isEmpty);
    await close(t);
  });

  testWidgets('点在板缝上、板外面：什么也不发生', (t) async {
    final s = makeStore()..session = null;
    final p = await open(t, store: s);
    final f = Lamp.me.fit;
    for (final o in [Offset(f.c.dx, f.c.dy - f.v + 12), Offset(f.c.dx, f.c.dy + f.v - 12), Offset(f.c.dx + f.u - 12, f.c.dy), Offset(3, f.c.dy - 60), Offset(f.size.width - 3, f.c.dy + 60)]) {
      await t.tapAt(o);
      await go(t, 500);
      expect((p.talk, p.tab, p.nav, Lamp.me.spot), (null, 0, 0, Spot.home), reason: '$o');
      expect(t.state<NavigatorState>(find.byType(Navigator)).canPop(), false, reason: '$o');
    }
    expect(s.session, isNull);
    // 按住一块板，手指滑到别处再松开：不算
    final g = await t.startGesture(pad(0));
    await g.moveTo(pad(2));
    await g.up();
    await go(t);
    expect((s.session, p.tab), (null, 0));
    await close(t);
  });

  for (final (size, scale) in const [(Size(360, 640), 1.0), (Size(360, 640), 1.3), (Size(393, 852), 1.0), (Size(1280, 800), 1.0), (Size(1000, 600), 1.0)]) {
    testWidgets('${size.width.toInt()}×${size.height.toInt()} 字放大 $scale 倍：分页、底栏、说话都放得下', (t) async {
      fakeRoadData = roadsFixture('swap')..['notice'] = '门紧了一点。';
      final p = await open(t, size: size, scale: scale);
      for (var i = 0; i < 4; i++) {
        final r = Lamp.me.fit.rect(Lamp.me.pads[i]);
        expect((Offset.zero & size).contains(r.topLeft) && (Offset.zero & size).contains(r.bottomRight), true, reason: '板 $i 在屏幕里 $r');
        expect(Lamp.me.fit.pad(r.center), i, reason: '板 $i 的中间点得到');
      }
      await tapOn(t, find.text('知道了'));
      for (var i = 0; i < orbTabs.length; i++) {
        p.turnTo(i);
        await go(t, 300);
      }
      p.turnTo(0);
      for (var i = 1; i < 4; i++) {
        p.go(i);
        await go(t, 600);
      }
      p.go(0);
      await go(t, 600);
      await say(t, '我想背单词');
      expect(find.text('放进去').hitTestable(), findsOneWidget);
      await tapOn(t, find.text('先不用'));
      await say(t, '我不想活了');
      expect(find.text('打过去'), findsOneWidget);
      p.home();
      await go(t);
      await close(t);
    });
  }

  testWidgets('听雨：没到最小的就停不记；到了记一次，问好点了吗', (t) async {
    final p = await open(t);
    p.turnTo(3);
    await go(t);
    await tapPad(t, 0);
    await tapOn(t, find.text('听够了'));
    expect((find.byType(RunPage).evaluate().length, did('did').length), (0, 0));
    expect(calls.where((c) => c.method == 'noise').map((c) => c.arguments), containsAllInOrder(['rain', 'off']));

    t.state<NavigatorState>(find.byType(Navigator)).push(MaterialPageRoute(builder: (_) => const RunPage(title: '听雨', say: '听。', rain: true, least: 0)));
    await go(t);
    await wait(t, 1100);
    expect(did('did').single, {'op': 'did', 'road': 'tired'});
    expect(find.text('记上了，想听多久都行。'), findsOneWidget);
    await wait(t, 1100);
    expect(did('did').length, 1, reason: '一次只记一回');
    await tapOn(t, find.text('听够了'));
    expect(find.text('好点了吗？'), findsOneWidget);
    await tapOn(t, find.text('好一点'));
    expect(did('feel').single, {'op': 'feel', 'road': 'tired', 'v': 2});
    expect((find.byType(AskPage).evaluate().length, Lamp.me.spot), (0, Spot.home));
    await close(t);
  });

  testWidgets('读一页：停够了翻页记一次，读到这里问一句', (t) async {
    await pumpApp(t, const ReadPage());
    dynamic state() => t.state(find.byType(ReadPage));
    await tapOn(t, find.text('下一页'));
    expect((did('turn').length, did('did').length), (1, 0), reason: '一翻就走的不算');
    state().shown = DateTime.now().subtract(const Duration(seconds: 20));
    await tapOn(t, find.text('下一页'));
    expect(did('did').single['road'], 'bored');
    state().shown = DateTime.now().subtract(const Duration(seconds: 20));
    await tapOn(t, find.text('下一页'));
    expect((did('turn').length, did('did').length), (3, 1));
    await tapOn(t, find.text('读到这里'));
    expect(find.text('好点了吗？'), findsOneWidget);
    await tapOn(t, find.text('一样'));
    expect(did('feel').single, {'op': 'feel', 'road': 'bored', 'v': 1});
    await close(t);
  });

  testWidgets('只写开头、写下第一步：写的东西留下来', (t) async {
    final s = makeStore()
      ..session = null
      ..notes = [];
    Future<void> write(bool step) async {
      Lamp.me.go(Spot.home);
      await pumpApp(t, const SizedBox());
      t.state<NavigatorState>(find.byType(Navigator)).push(MaterialPageRoute(builder: (_) => WritePage(store: s, step: step)));
      await go(t);
    }

    await write(false);
    await t.enterText(find.byType(TextField), '打开作业，抄下题目。');
    await tapOn(t, find.text('停在这里'));
    expect((s.notes.first.kind, s.notes.first.text), ('write', '打开作业，抄下题目。'));
    expect((did('did').length, find.byType(WritePage).evaluate().length), (0, 0), reason: '不到 2 分钟不记');

    await write(true);
    await tapOn(t, find.text('写好了'));
    expect(did('first'), isEmpty);
    await t.enterText(find.byType(TextField), '打开文档');
    await tapOn(t, find.text('写好了'));
    expect(did('first').single['text'], '打开文档');
    expect(did('did').single['road'], 'avoid');
    expect(s.notes.first.text, '打开文档');
    await tapOn(t, find.text('更差'));
    expect(did('feel').single, {'op': 'feel', 'road': 'avoid', 'v': 0});
    await close(t);
  });

  testWidgets('「现在就走」：现在用哪个小习惯，就开始哪个', (t) async {
    for (final (road, habit, type) in [('tired', 'rain', RunPage), ('tired', 'eyes', RunPage), ('bored', 'read', ReadPage), ('avoid', 'start', WritePage), ('avoid', 'step', WritePage), ('avoid', 'desk', RunPage), ('bored', 'photo', null)]) {
      final data = roadsFixture();
      for (final r in data['roads'] as List) {
        if (r['id'] == road) r['habit'] = habit;
      }
      await pumpApp(t, Builder(builder: (c) => Center(child: TextButton(onPressed: () => startRoad(c, makeStore(), data, road), child: const Text('走')))));
      ops.clear();
      await tapOn(t, find.text('走'));
      if (type == null) {
        expect(did('start').single['road'], road);
      } else {
        expect(find.byType(type), findsOneWidget, reason: habit);
      }
    }
    await close(t);
  });

  testWidgets('认不了话的设备上点灯球：输入框直接能打字', (t) async {
    final p = await open(t);
    await t.tapAt(Lamp.me.ball);
    await go(t);
    expect(p.box.hasFocus, true);
    await close(t);
  });

  testWidgets('用过输入框以后，键盘还能换分页', (t) async {
    final p = await open(t);
    await say(t, '我想背单词');
    await tapOn(t, find.text('先不用'));
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await go(t);
    expect(p.tab, 1);
    await close(t);
  });

  testWidgets('「画面会动」关着时，小提示换成「记上了」不报错', (t) async {
    await open(t);
    await say(t, '背完了');
    await tapOn(t, find.text('记上'));
    expect(find.text('记上了'), findsOneWidget);
    await close(t);
  });

  testWidgets('守护没开：那块板说一声，点了去开；今天那块没计划时开口问', (t) async {
    Guard.testPlatform = 'android';
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async => c.method == 'status' ? {'accessibility': false} : fakeNative(c));
    final s = makeStore()
      ..session = null
      ..goals = [];
    final p = await open(t, store: s);
    expect(p.pads[2].sub, '没打开\n点这里去开');
    await tapPad(t, 2);
    expect(opened, ['accessibility']);
    expect(p.pads[0].sub, '还空着\n说一句就排上');
    await tapPad(t, 0);
    expect(p.talk, Spot.listen);
    p.home();
    await go(t);
    await close(t);
  });
}
